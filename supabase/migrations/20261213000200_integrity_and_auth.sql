-- DRAFT. Helpers are not in an exposed schema; SECURITY DEFINER uses qualified names.
begin;
create function ecoquest_private.is_active_user() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((auth.jwt()->>'is_anonymous')::boolean, false) = false
    and exists (select 1 from ecoquest.profiles p where p.id = auth.uid() and p.status = 'active');
$$;
create function ecoquest_private.is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select ecoquest_private.is_active_user() and exists (
    select 1 from ecoquest.user_roles r where r.user_id = auth.uid() and r.role = 'admin');
$$;
create function ecoquest_private.actor(p_admin boolean default false) returns uuid
language plpgsql stable security definer set search_path = '' as $$
begin
  if not ecoquest_private.is_active_user() or (p_admin and not ecoquest_private.is_admin()) then
    raise exception 'Not authorized' using errcode = '42501';
  end if;
  return auth.uid();
end $$;
create function ecoquest_private.slot_starts(p_day date, p_minute integer) returns timestamptz
language sql immutable set search_path = '' as $$
  select (p_day::timestamp + p_minute * interval '1 minute') at time zone 'America/Lima';
$$;

-- Never read role, balance, status or photos from user-editable signup metadata.
create function ecoquest_private.initial_display_name(p_metadata jsonb) returns text
language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(p_metadata->'full_name') = 'string' then
    coalesce(nullif(left(btrim(regexp_replace(p_metadata->>'full_name','\s+',' ','g')),100),''),'Ciudadano')
    else 'Ciudadano' end;
$$;
create function ecoquest_private.on_auth_user_created() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into ecoquest.profiles(id, display_name)
    values (new.id, ecoquest_private.initial_display_name(new.raw_user_meta_data));
  insert into ecoquest.user_roles(user_id, role) values (new.id, 'citizen');
  insert into ecoquest.point_accounts(user_id) values (new.id);
  return new;
end $$;
create trigger ecoquest_auth_user_created after insert on auth.users
  for each row execute function ecoquest_private.on_auth_user_created();
-- If the project already has Auth users, add only missing citizen profiles, not admins.
insert into ecoquest.profiles(id, display_name)
select u.id, ecoquest_private.initial_display_name(u.raw_user_meta_data)
from auth.users u where true on conflict (id) do nothing;
insert into ecoquest.user_roles(user_id) select id from ecoquest.profiles where true on conflict do nothing;
insert into ecoquest.point_accounts(user_id) select id from ecoquest.profiles where true on conflict do nothing;

create function ecoquest_private.audit_role() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into ecoquest_private.role_audit(user_id, previous_role, next_role, database_actor)
  values (new.user_id, case when tg_op = 'UPDATE' then old.role else null end, new.role, session_user);
  return new;
end $$;
create trigger role_audit after insert or update on ecoquest.user_roles
  for each row execute function ecoquest_private.audit_role();

create function ecoquest_private.guard_slot() returns trigger
language plpgsql security definer set search_path = '' as $$
declare used integer;
begin
  if tg_op = 'UPDATE' and row(new.id,new.sector_id,new.service_date,new.start_minute,new.end_minute)
      is distinct from row(old.id,old.sector_id,old.service_date,old.start_minute,old.end_minute) then
    raise exception 'Slot identity is immutable; create another slot';
  end if;
  -- Trusted imports may contain past slots; API permissions alone do not allow them.
  if auth.uid() is not null and ecoquest_private.slot_starts(new.service_date,new.start_minute) <= now() then
    raise exception 'Configure a future slot';
  end if;
  select count(*) into used from ecoquest.collection_requests r where r.slot_id = new.id and r.status <> 'cancelled';
  if new.capacity < used then raise exception 'Capacity cannot be below existing reservations'; end if;
  return new;
end $$;
create trigger guard_slot before insert or update on ecoquest.collection_slots
  for each row execute function ecoquest_private.guard_slot();

create function ecoquest_private.guard_request() returns trigger
language plpgsql security definer set search_path = '' as $$
declare s ecoquest.collection_slots; n integer;
begin
  if tg_op = 'INSERT' then
    select * into strict s from ecoquest.collection_slots where id = new.slot_id for update;
    if auth.uid() is not null then
      if new.status <> 'pending' or not s.enabled or ecoquest_private.slot_starts(s.service_date,s.start_minute) <= now() then
        raise exception 'Slot unavailable or invalid initial state';
      end if;
    end if;
    select count(*) into n from ecoquest.collection_requests where slot_id = s.id and status <> 'cancelled';
    if new.status <> 'cancelled' and n >= s.capacity then raise exception 'No capacity remaining'; end if;
    if new.scheduled_date <> s.service_date then raise exception 'Invalid date snapshot'; end if;
  else
    if (to_jsonb(new) - 'status' - 'cancellation_reason' - 'code' - 'address_key') is distinct from
       (to_jsonb(old) - 'status' - 'cancellation_reason' - 'code' - 'address_key') then
      raise exception 'Request details and snapshots are immutable';
    end if;
    if new.status is distinct from old.status and not (
      (old.status = 'pending' and new.status in ('confirmed','cancelled')) or
      (old.status = 'confirmed' and new.status in ('onTheWay','cancelled')) or
      (old.status = 'onTheWay' and new.status in ('completed','cancelled'))
    ) then raise exception 'Invalid state transition'; end if;
    if new.status = old.status and new.cancellation_reason is distinct from old.cancellation_reason then
      raise exception 'Cancellation reason is immutable';
    end if;
  end if;
  return new;
end $$;
create trigger guard_request before insert or update on ecoquest.collection_requests
  for each row execute function ecoquest_private.guard_request();
create function ecoquest_private.record_status() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    insert into ecoquest.collection_status_events(request_id,previous_status,next_status,reason,actor_id)
    values (new.id, case when tg_op = 'UPDATE' then old.status else null end, new.status, new.cancellation_reason, auth.uid());
  end if;
  return new;
end $$;
create trigger record_status after insert or update on ecoquest.collection_requests
  for each row execute function ecoquest_private.record_status();

create function ecoquest_private.append_only() returns trigger
language plpgsql set search_path = '' as $$
begin raise exception 'Append-only record: updates/deletes are forbidden'; end $$;
create trigger immutable_activities before update or delete on ecoquest.collection_activities
  for each row execute function ecoquest_private.append_only();
create trigger immutable_entries before update or delete on ecoquest.point_entries
  for each row execute function ecoquest_private.append_only();
create trigger immutable_status_events before update or delete on ecoquest.collection_status_events
  for each row execute function ecoquest_private.append_only();
create trigger no_request_delete before delete on ecoquest.collection_requests
  for each row execute function ecoquest_private.append_only();

create function ecoquest_private.guard_activity() returns trigger
language plpgsql security definer set search_path = '' as $$
declare start_time timestamptz; st ecoquest.collection_status;
begin
  select ecoquest_private.slot_starts(s.service_date,s.start_minute),r.status into strict start_time,st
    from ecoquest.collection_requests r join ecoquest.collection_slots s on s.id=r.slot_id where r.id=new.request_id;
  if st not in ('onTheWay','completed') or new.validated_at < start_time then
    raise exception 'Activity cannot be validated before the scheduled start or outside transit/completion';
  end if;
  if auth.uid() is not null and (new.legacy or not ecoquest_private.is_admin() or new.validated_by is distinct from auth.uid()) then
    raise exception 'Invalid validator' using errcode='42501';
  end if;
  return new;
end $$;
create trigger guard_activity before insert on ecoquest.collection_activities
  for each row execute function ecoquest_private.guard_activity();

create function ecoquest_private.guard_entry() returns trigger
language plpgsql security definer set search_path = '' as $$
declare balance numeric; owner_id uuid; expected bigint;
begin
  perform 1 from ecoquest.point_accounts where user_id = new.user_id for update;
  if not found then raise exception 'Missing account'; end if;
  select coalesce(sum(delta),0) into balance from ecoquest.point_entries where user_id = new.user_id;
  if balance + new.delta < 0 then raise exception 'Insufficient points'; end if;
  if new.kind = 'collection_credit' then
    select r.user_id, a.awarded_points into owner_id, expected
      from ecoquest.collection_activities a join ecoquest.collection_requests r on r.id = a.request_id
      where a.request_id = new.request_id;
    if owner_id is distinct from new.user_id or expected is distinct from new.delta then
      raise exception 'Credit does not match its validated activity';
    end if;
  elsif new.kind = 'redemption_debit' then
    select user_id, -points_spent into owner_id, expected from ecoquest.reward_redemptions where id = new.redemption_id;
    if owner_id is distinct from new.user_id or expected is distinct from new.delta then
      raise exception 'Debit does not match its redemption';
    end if;
  end if;
  return new;
end $$;
create trigger guard_entry before insert on ecoquest.point_entries
  for each row execute function ecoquest_private.guard_entry();

-- Cross-table invariants are checked at transaction end, including trusted imports.
create function ecoquest_private.check_request_credit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare rid uuid; st ecoquest.collection_status; acts integer; credits integer;
begin
  if tg_table_name = 'collection_requests' then rid := new.id; else rid := new.request_id; end if;
  if rid is null then return null; end if;
  select status into st from ecoquest.collection_requests where id = rid;
  select count(*) into acts from ecoquest.collection_activities where request_id = rid;
  select count(*) into credits from ecoquest.point_entries where request_id = rid;
  if (st = 'completed' and (acts <> 1 or credits <> 1)) or
     (st <> 'completed' and (acts <> 0 or credits <> 0)) then
    raise exception 'Completed request, validation and credit must commit together';
  end if;
  return null;
end $$;
create constraint trigger request_credit_consistent after insert or update on ecoquest.collection_requests
  deferrable initially deferred for each row execute function ecoquest_private.check_request_credit();
create constraint trigger activity_credit_consistent after insert on ecoquest.collection_activities
  deferrable initially deferred for each row execute function ecoquest_private.check_request_credit();
create constraint trigger entry_credit_consistent after insert on ecoquest.point_entries
  deferrable initially deferred for each row execute function ecoquest_private.check_request_credit();

create function ecoquest_private.guard_redemption() returns trigger
language plpgsql set search_path = '' as $$
begin
  if (to_jsonb(new) - 'delivered_at' - 'delivered_by' - 'code') is distinct from
     (to_jsonb(old) - 'delivered_at' - 'delivered_by' - 'code') or
     (old.delivered_at is not null and row(new.delivered_at,new.delivered_by) is distinct from row(old.delivered_at,old.delivered_by)) then
    raise exception 'Receipt and delivery are immutable';
  end if;
  return new;
end $$;
create trigger guard_redemption before update on ecoquest.reward_redemptions
  for each row execute function ecoquest_private.guard_redemption();
create trigger no_redemption_delete before delete on ecoquest.reward_redemptions
  for each row execute function ecoquest_private.append_only();
create function ecoquest_private.check_redemption_debit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare rid uuid;
begin
  if tg_table_name = 'reward_redemptions' then rid := new.id; else rid := new.redemption_id; end if;
  if rid is not null and not exists (select 1 from ecoquest.point_entries where redemption_id = rid) then
    raise exception 'Redemption and debit must commit together';
  end if;
  return null;
end $$;
create constraint trigger receipt_debit_consistent after insert on ecoquest.reward_redemptions
  deferrable initially deferred for each row execute function ecoquest_private.check_redemption_debit();
create constraint trigger debit_receipt_consistent after insert on ecoquest.point_entries
  deferrable initially deferred for each row execute function ecoquest_private.check_redemption_debit();

create function ecoquest_private.check_gamification() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from ecoquest.points_steps) <> 3 or
     not exists (select 1 from ecoquest.gamification_levels where minimum_points = 0) then
    raise exception 'Exactly three steps and a zero-point level are required';
  end if;
  return null;
end $$;
create constraint trigger steps_complete after insert or update or delete on ecoquest.points_steps
  deferrable initially deferred for each row execute function ecoquest_private.check_gamification();
create constraint trigger levels_complete after insert or update or delete on ecoquest.gamification_levels
  deferrable initially deferred for each row execute function ecoquest_private.check_gamification();

create function ecoquest_private.require_photo(p_id uuid, p_bucket text, p_owner uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
declare a ecoquest.photo_assets;
begin
  if p_id is null then return; end if;
  select * into a from ecoquest.photo_assets where id = p_id for share;
  if not found or a.state <> 'ready' or a.bucket_id <> p_bucket or
     (p_owner is not null and a.uploaded_by <> p_owner) then raise exception 'Photo is not attachable'; end if;
end $$;
create function ecoquest_private.guard_photo_reference() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'profiles' then
    new.display_name := btrim(regexp_replace(new.display_name,'\s+',' ','g'));
    perform ecoquest_private.require_photo(new.avatar_photo_id,'ecoquest-avatars',new.id);
    new.updated_at := now();
  elsif tg_table_name = 'ecopoint_photos' then
    perform ecoquest_private.require_photo(new.photo_id,'ecoquest-ecopoints');
  elsif tg_table_name = 'rewards' then
    perform ecoquest_private.require_photo(new.photo_id,'ecoquest-rewards');
  elsif tg_table_name = 'reward_redemptions' then
    perform ecoquest_private.require_photo(new.photo_snapshot_id,'ecoquest-rewards');
  end if;
  return new;
end $$;
create trigger profile_photo before insert or update on ecoquest.profiles
  for each row execute function ecoquest_private.guard_photo_reference();
create trigger ecopoint_photo before insert or update on ecoquest.ecopoint_photos
  for each row execute function ecoquest_private.guard_photo_reference();
create trigger reward_photo before insert or update on ecoquest.rewards
  for each row execute function ecoquest_private.guard_photo_reference();
create trigger receipt_photo before insert or update on ecoquest.reward_redemptions
  for each row execute function ecoquest_private.guard_photo_reference();

create function ecoquest_private.check_ecopoint_acceptance() returns trigger
language plpgsql security definer set search_path = '' as $$
declare eid uuid;
begin
  if tg_table_name = 'ecopoints' then eid := new.id;
  elsif tg_op = 'DELETE' then eid := old.ecopoint_id;
  else eid := new.ecopoint_id; end if;
  if exists (select 1 from ecoquest.ecopoints where id=eid) and
     not exists (select 1 from ecoquest.ecopoint_acceptance where ecopoint_id=eid) then
    raise exception 'An ecopoint must accept at least one material group';
  end if;
  if tg_table_name='ecopoint_acceptance' and tg_op='UPDATE' then
    if old.ecopoint_id<>new.ecopoint_id and exists(select 1 from ecoquest.ecopoints where id=old.ecopoint_id)
      and not exists(select 1 from ecoquest.ecopoint_acceptance where ecopoint_id=old.ecopoint_id) then
      raise exception 'The previous ecopoint must retain at least one material group';
    end if;
  end if;
  return null;
end $$;
create constraint trigger ecopoint_has_acceptance after insert or update on ecoquest.ecopoints
  deferrable initially deferred for each row execute function ecoquest_private.check_ecopoint_acceptance();
create constraint trigger acceptance_not_empty after insert or update or delete on ecoquest.ecopoint_acceptance
  deferrable initially deferred for each row execute function ecoquest_private.check_ecopoint_acceptance();

revoke execute on all functions in schema ecoquest_private from public, anon, authenticated, service_role;
commit;
