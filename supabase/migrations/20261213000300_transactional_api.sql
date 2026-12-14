-- DRAFT. Each RPC call is one PostgreSQL transaction; no client-side financial writes.
begin;
create function ecoquest.request_collection(
  p_operation_id text, p_material_code text, p_slot_id uuid, p_address text,
  p_latitude numeric default null, p_longitude numeric default null
) returns ecoquest.collection_requests
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := ecoquest_private.actor(); s ecoquest.collection_slots;
  previous ecoquest.collection_requests; result ecoquest.collection_requests;
  clean text := btrim(regexp_replace(p_address,'\s+',' ','g')); used integer;
begin
  if p_operation_id is null or length(btrim(p_operation_id)) not between 1 and 200 then raise exception 'Invalid operation ID'; end if;
  if clean is null or length(clean) not between 5 and 300 then raise exception 'Invalid address'; end if;
  select * into strict s from ecoquest.collection_slots where id = p_slot_id for update;
  select * into previous from ecoquest.collection_requests where user_id = uid and operation_id = p_operation_id;
  if found then
    if row(previous.material_code,previous.slot_id,previous.address,previous.latitude,previous.longitude)
      is distinct from row(p_material_code,p_slot_id,clean,p_latitude,p_longitude) then
      raise exception 'Idempotency key reused with another payload';
    end if;
    return previous;
  end if;
  if not s.enabled or ecoquest_private.slot_starts(s.service_date,s.start_minute) <= now() then raise exception 'Slot not available'; end if;
  select count(*) into used from ecoquest.collection_requests where slot_id = s.id and status <> 'cancelled';
  if used >= s.capacity then raise exception 'Slot exhausted'; end if;
  insert into ecoquest.collection_requests(user_id,material_code,slot_id,operation_id,address,latitude,longitude,
    owner_name_snapshot,scheduled_date,sector_name_snapshot,slot_capacity_snapshot,slot_enabled_snapshot)
  select uid,p_material_code,s.id,p_operation_id,clean,p_latitude,p_longitude,
    p.display_name,s.service_date,c.name,s.capacity,s.enabled
  from ecoquest.profiles p cross join ecoquest.collection_sectors c where p.id = uid and c.id = s.sector_id
  returning * into result;
  return result;
end $$;

create function ecoquest.admin_change_collection_status(
  p_request_id uuid, p_next ecoquest.collection_status, p_reason text default null
) returns ecoquest.collection_requests
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); sid uuid; r ecoquest.collection_requests;
begin
  if p_next not in ('confirmed','onTheWay','cancelled') or p_next is null then
    raise exception 'Use complete_collection to validate and complete';
  end if;
  select slot_id into strict sid from ecoquest.collection_requests where id = p_request_id;
  -- Same order for every collection mutation: slot -> request -> account.
  perform 1 from ecoquest.collection_slots where id = sid for update;
  select * into strict r from ecoquest.collection_requests where id = p_request_id for update;
  if r.status = p_next then
    if p_next = 'cancelled' and r.cancellation_reason is distinct from btrim(p_reason) then
      raise exception 'Cancellation is already finalized with another reason';
    end if;
    return r;
  end if;
  update ecoquest.collection_requests set status = p_next,
    cancellation_reason = case when p_next = 'cancelled' then btrim(p_reason) else null end
  where id = r.id returning * into r;
  return r;
end $$;

create function ecoquest.complete_collection(p_request_id uuid, p_weight_kg numeric)
returns ecoquest.collection_activities
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); sid uuid; r ecoquest.collection_requests;
  s ecoquest.collection_slots; a ecoquest.collection_activities; rate numeric;
begin
  if p_weight_kg is null or not (p_weight_kg > 0 and p_weight_kg <= 10000) then raise exception 'Invalid weight'; end if;
  select slot_id into strict sid from ecoquest.collection_requests where id = p_request_id;
  select * into strict s from ecoquest.collection_slots where id = sid for update;
  select * into strict r from ecoquest.collection_requests where id = p_request_id for update;
  if r.status = 'completed' then
    select * into strict a from ecoquest.collection_activities where request_id = r.id;
    if a.weight_kg is distinct from p_weight_kg then raise exception 'Already validated with another weight'; end if;
    return a;
  end if;
  if r.status <> 'onTheWay' or ecoquest_private.slot_starts(s.service_date,s.start_minute) > now() then
    raise exception 'Only a scheduled collection in transit can be validated';
  end if;
  perform 1 from ecoquest.point_accounts where user_id = r.user_id for update;
  select points_per_kg into strict rate from ecoquest.collection_materials
    where material_code = r.material_code for share;
  insert into ecoquest.collection_activities(request_id,weight_kg,applied_rate,validated_by)
    values (r.id,p_weight_kg,rate,uid) returning * into a;
  update ecoquest.collection_requests set status = 'completed' where id = r.id;
  insert into ecoquest.point_entries(user_id,kind,delta,request_id,description)
    values (r.user_id,'collection_credit',a.awarded_points,r.id,'Recolección validada ' || r.code);
  return a;
end $$;

create function ecoquest.redeem_reward(p_reward_id uuid, p_expected_cost bigint, p_operation_id text)
returns ecoquest.reward_redemptions
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(); r ecoquest.rewards;
  receipt ecoquest.reward_redemptions; balance numeric;
begin
  if p_operation_id is null or length(btrim(p_operation_id)) not between 1 and 200 then raise exception 'Invalid operation ID'; end if;
  -- Serialize every debit for this account, including retries on different devices.
  perform 1 from ecoquest.point_accounts where user_id = uid for update;
  select * into receipt from ecoquest.reward_redemptions where user_id = uid and operation_id = p_operation_id;
  if found then
    if receipt.reward_id is distinct from p_reward_id or receipt.points_spent is distinct from p_expected_cost then
      raise exception 'Idempotency key reused with another payload';
    end if;
    return receipt;
  end if;
  select * into strict r from ecoquest.rewards where id = p_reward_id for update;
  if not r.active or r.stock < 1 then raise exception 'Reward unavailable or exhausted'; end if;
  if r.cost is distinct from p_expected_cost then raise exception 'Price changed; confirmation required'; end if;
  select coalesce(sum(delta),0) into balance from ecoquest.point_entries where user_id = uid;
  if balance < r.cost then raise exception 'Insufficient points'; end if;
  insert into ecoquest.reward_redemptions(user_id,reward_id,operation_id,points_spent,title_snapshot,owner_name_snapshot,photo_snapshot_id)
    select uid,r.id,p_operation_id,r.cost,r.name,p.display_name,r.photo_id from ecoquest.profiles p where p.id = uid
    returning * into receipt;
  update ecoquest.rewards set stock = stock - 1, revision = revision + 1 where id = r.id;
  insert into ecoquest.point_entries(user_id,kind,delta,redemption_id,description)
    values (uid,'redemption_debit',-r.cost,receipt.id,receipt.title_snapshot);
  return receipt;
end $$;

create function ecoquest.admin_confirm_reward_delivery(p_redemption_id uuid)
returns ecoquest.reward_redemptions
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); r ecoquest.reward_redemptions;
begin
  select * into strict r from ecoquest.reward_redemptions where id = p_redemption_id for update;
  if r.delivered_at is not null then return r; end if;
  update ecoquest.reward_redemptions set delivered_at = now(), delivered_by = uid where id = r.id returning * into r;
  return r; -- No stock or balance mutation here.
end $$;

create function ecoquest.admin_save_reward(
  p_id uuid, p_expected_revision bigint, p_name text, p_description text,
  p_category_id uuid, p_cost bigint, p_stock integer, p_photo_id uuid,
  p_active boolean, p_demonstrative boolean
) returns ecoquest.rewards
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); r ecoquest.rewards;
begin
  if p_id is null then
    insert into ecoquest.rewards(name,description,category_id,cost,stock,photo_id,active,demonstrative)
      values (btrim(p_name),btrim(p_description),p_category_id,p_cost,p_stock,p_photo_id,p_active,p_demonstrative)
      returning * into r;
  else
    select * into strict r from ecoquest.rewards where id = p_id for update;
    if r.revision is distinct from p_expected_revision then raise exception 'Stale reward revision; reload before saving'; end if;
    update ecoquest.rewards set name=btrim(p_name), description=btrim(p_description), category_id=p_category_id,
      cost=p_cost, stock=p_stock, photo_id=p_photo_id, active=p_active, demonstrative=p_demonstrative,
      revision=revision+1 where id = p_id returning * into r;
  end if;
  return r;
end $$;

create function ecoquest.admin_save_slot(
  p_id uuid, p_sector_id uuid, p_date date, p_start_minute integer,
  p_end_minute integer, p_capacity integer, p_enabled boolean
) returns ecoquest.collection_slots
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); s ecoquest.collection_slots;
begin
  if p_id is null then
    insert into ecoquest.collection_slots(sector_id,service_date,start_minute,end_minute,capacity,enabled)
      values (p_sector_id,p_date,p_start_minute,p_end_minute,p_capacity,p_enabled) returning * into s;
  else
    select * into strict s from ecoquest.collection_slots where id = p_id for update;
    if row(s.sector_id,s.service_date,s.start_minute,s.end_minute)
      is distinct from row(p_sector_id,p_date,p_start_minute,p_end_minute) then
      raise exception 'Create a new slot to change date, sector or hours';
    end if;
    update ecoquest.collection_slots set capacity=p_capacity, enabled=p_enabled where id=p_id returning * into s;
  end if;
  return s;
end $$;

create function ecoquest.collection_availability(p_from date, p_to date, p_sector_id uuid default null)
returns table (slot_id uuid, sector_id uuid, sector_name text, service_date date,
  start_minute integer, end_minute integer, capacity integer, enabled boolean,
  reserved integer, remaining integer, available boolean)
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor();
begin
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 62 then raise exception 'Date range must not exceed 62 days'; end if;
  -- SECURITY DEFINER intentionally counts ALL owners, but returns aggregates only.
  return query select s.id,s.sector_id,c.name,s.service_date,s.start_minute,s.end_minute,s.capacity,s.enabled,
    count(r.id)::integer, greatest(s.capacity-count(r.id)::integer,0),
    s.enabled and ecoquest_private.slot_starts(s.service_date,s.start_minute) > now() and count(r.id) < s.capacity
  from ecoquest.collection_slots s join ecoquest.collection_sectors c on c.id=s.sector_id
  left join ecoquest.collection_requests r on r.slot_id=s.id and r.status <> 'cancelled'
  where s.service_date between p_from and p_to and (p_sector_id is null or s.sector_id=p_sector_id)
  group by s.id,c.name order by s.service_date,s.start_minute;
end $$;

revoke execute on all functions in schema ecoquest from public, anon, authenticated, service_role;
commit;
