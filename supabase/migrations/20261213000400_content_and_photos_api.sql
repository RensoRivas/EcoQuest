-- DRAFT. Atomic document edits and immutable Storage object lifecycle.
begin;
create function ecoquest.admin_save_ecopoint(
  p_id uuid, p_expected_revision bigint, p_name text, p_address text,
  p_latitude numeric, p_longitude numeric, p_opening_hours text, p_description text,
  p_active boolean, p_demonstrative boolean, p_acceptance jsonb,
  p_daily_hours jsonb, p_recommendations jsonb, p_photo_id uuid
) returns ecoquest.ecopoints
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); e ecoquest.ecopoints;
begin
  if jsonb_typeof(p_acceptance) is distinct from 'array' or jsonb_array_length(p_acceptance) = 0 or
     jsonb_typeof(p_daily_hours) is distinct from 'object' or jsonb_typeof(p_recommendations) is distinct from 'array' then
    raise exception 'Invalid ecopoint details';
  end if;
  if exists (select 1 from jsonb_each(p_daily_hours) h where jsonb_typeof(h.value) <> 'string') or
     exists (select 1 from jsonb_array_elements(p_recommendations) v where jsonb_typeof(v) <> 'string') then
    raise exception 'Hours and recommendations must be strings';
  end if;
  if p_id is null then
    insert into ecoquest.ecopoints(name,address,latitude,longitude,opening_hours,description,active,demonstrative)
      values (btrim(p_name),btrim(p_address),p_latitude,p_longitude,btrim(p_opening_hours),btrim(p_description),p_active,p_demonstrative)
      returning * into e;
  else
    select * into strict e from ecoquest.ecopoints where id=p_id for update;
    if e.revision is distinct from p_expected_revision then raise exception 'Stale ecopoint; reload and merge changes'; end if;
    update ecoquest.ecopoints set name=btrim(p_name),address=btrim(p_address),latitude=p_latitude,longitude=p_longitude,
      opening_hours=btrim(p_opening_hours),description=btrim(p_description),active=p_active,demonstrative=p_demonstrative,
      revision=revision+1,updated_at=now() where id=p_id returning * into e;
    delete from ecoquest.ecopoint_acceptance where ecopoint_id=e.id;
    delete from ecoquest.ecopoint_hours where ecopoint_id=e.id;
    delete from ecoquest.ecopoint_recommendations where ecopoint_id=e.id;
    delete from ecoquest.ecopoint_photos where ecopoint_id=e.id;
  end if;
  insert into ecoquest.ecopoint_acceptance(ecopoint_id,group_code,informational_points_per_kg)
    select e.id,x.group_code,x.rate from jsonb_to_recordset(p_acceptance) as x(group_code text,rate numeric);
  insert into ecoquest.ecopoint_hours(ecopoint_id,iso_weekday,display_hours)
    select e.id,h.key::integer,h.value from jsonb_each_text(p_daily_hours) h;
  insert into ecoquest.ecopoint_recommendations(ecopoint_id,position,body)
    select e.id,(v.n-1)::integer,v.body from jsonb_array_elements_text(p_recommendations) with ordinality v(body,n);
  if p_photo_id is not null then insert into ecoquest.ecopoint_photos(ecopoint_id,photo_id) values(e.id,p_photo_id); end if;
  return e;
end $$;

create function ecoquest.admin_save_guide_education(p_expected_revision bigint,p_title text,p_description text)
returns ecoquest.guide_education
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); r ecoquest.guide_education;
begin
  select * into strict r from ecoquest.guide_education where singleton for update;
  if r.revision is distinct from p_expected_revision then raise exception 'Stale education revision'; end if;
  update ecoquest.guide_education set title=btrim(p_title),description=btrim(p_description),revision=revision+1
    where singleton returning * into r;
  return r;
end $$;

create function ecoquest.admin_save_guide_category(
  p_material_code text,p_expected_revision bigint,p_summary text,p_description text,
  p_accepted jsonb,p_warnings jsonb
) returns ecoquest.guide_categories
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); r ecoquest.guide_categories;
begin
  if jsonb_typeof(p_accepted) is distinct from 'array' or jsonb_typeof(p_warnings) is distinct from 'array' then
    raise exception 'Arrays required';
  end if;
  if jsonb_array_length(p_accepted)>1000 or jsonb_array_length(p_warnings)>1000 then raise exception 'Content limit exceeded'; end if;
  if exists (select 1 from jsonb_array_elements(p_accepted) x where jsonb_typeof(x) <> 'object'
    or jsonb_typeof(x->'name') is distinct from 'string' or jsonb_typeof(x->'description') is distinct from 'string'
    or (x ? 'classification' and jsonb_typeof(x->'classification') <> 'string')) or
    exists (select 1 from jsonb_array_elements(p_warnings) x where jsonb_typeof(x)<>'string') then
    raise exception 'Invalid educational entries';
  end if;
  select * into strict r from ecoquest.guide_categories where material_code=p_material_code for update;
  if r.revision is distinct from p_expected_revision then raise exception 'Stale guide category; reload'; end if;
  update ecoquest.guide_categories set summary=btrim(p_summary),description=btrim(p_description),revision=revision+1
    where material_code=p_material_code returning * into r;
  delete from ecoquest.guide_accepted_waste where material_code=p_material_code;
  delete from ecoquest.guide_warnings where material_code=p_material_code;
  insert into ecoquest.guide_accepted_waste(material_code,position,name,description,classification)
    select p_material_code,(v.n-1)::integer,btrim(v.item->>'name'),btrim(v.item->>'description'),coalesce(v.item->>'classification','')
    from jsonb_array_elements(p_accepted) with ordinality v(item,n);
  insert into ecoquest.guide_warnings(material_code,position,body)
    select p_material_code,(v.n-1)::integer,btrim(v.body) from jsonb_array_elements_text(p_warnings) with ordinality v(body,n);
  return r;
end $$;

create function ecoquest.admin_save_gamification(
  p_expected_revision bigint,p_motivation text,p_validation_message text,p_steps jsonb,p_levels jsonb
) returns ecoquest.gamification_settings
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(true); r ecoquest.gamification_settings;
begin
  if jsonb_typeof(p_steps) is distinct from 'array' or jsonb_typeof(p_levels) is distinct from 'array' then raise exception 'Arrays required'; end if;
  if jsonb_array_length(p_steps)<>3 or jsonb_array_length(p_levels) not between 1 and 1000 then raise exception 'Invalid steps or levels'; end if;
  if exists (select 1 from jsonb_array_elements(p_steps) x where jsonb_typeof(x)<>'object'
      or jsonb_typeof(x->'title') is distinct from 'string'
      or jsonb_typeof(x->'description') is distinct from 'string') or
     exists (select 1 from jsonb_array_elements(p_levels) x where jsonb_typeof(x)<>'object'
      or jsonb_typeof(x->'name') is distinct from 'string'
      or jsonb_typeof(x->'minimum_points') is distinct from 'number'
      or (x->>'minimum_points') !~ '^[0-9]+$') then
    raise exception 'Step titles/descriptions and level names must be strings; thresholds must be JSON integers';
  end if;
  select * into strict r from ecoquest.gamification_settings where singleton for update;
  if r.revision is distinct from p_expected_revision then raise exception 'Stale gamification settings'; end if;
  update ecoquest.gamification_settings set motivation=btrim(p_motivation),validation_message=btrim(p_validation_message),revision=revision+1
    where singleton returning * into r;
  delete from ecoquest.points_steps;
  delete from ecoquest.gamification_levels;
  insert into ecoquest.points_steps(position,title,description)
    select v.n::integer,btrim(v.item->>'title'),btrim(v.item->>'description') from jsonb_array_elements(p_steps) with ordinality v(item,n);
  insert into ecoquest.gamification_levels(name,minimum_points)
    select btrim(x.name),x.minimum_points from jsonb_to_recordset(p_levels) as x(name text,minimum_points bigint);
  return r;
end $$;

create function ecoquest.prepare_photo(p_bucket_id text,p_mime_type text) returns ecoquest.photo_assets
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(); photo_uuid uuid := gen_random_uuid(); result ecoquest.photo_assets; ext text;
begin
  if p_bucket_id is null or p_bucket_id not in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards') then raise exception 'Unknown bucket'; end if;
  if p_bucket_id<>'ecoquest-avatars' and not ecoquest_private.is_admin() then raise exception 'Admin photo permission required' using errcode='42501'; end if;
  ext := case p_mime_type when 'image/jpeg' then '.jpg' when 'image/png' then '.png' when 'image/webp' then '.webp' else null end;
  if ext is null then raise exception 'Unsupported image type'; end if;
  perform 1 from ecoquest.profiles where id=uid for update;
  if (select count(*) from ecoquest.photo_assets where uploaded_by=uid and state='pending') >= 20 then raise exception 'Too many pending uploads; retire unused ones'; end if;
  insert into ecoquest.photo_assets(id,bucket_id,object_path,uploaded_by,mime_type)
    values(photo_uuid,p_bucket_id,uid::text||'/'||photo_uuid::text||ext,uid,p_mime_type) returning * into result;
  return result;
end $$;

create function ecoquest.finalize_photo(p_photo_id uuid) returns ecoquest.photo_assets
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(); a ecoquest.photo_assets;
begin
  select * into strict a from ecoquest.photo_assets where id=p_photo_id for update;
  if a.uploaded_by<>uid or (a.bucket_id<>'ecoquest-avatars' and not ecoquest_private.is_admin()) then raise exception 'Not authorized' using errcode='42501'; end if;
  if a.state='ready' then return a; end if;
  if a.state<>'pending' then raise exception 'Retired photo'; end if;
  if not exists(select 1 from storage.objects o where o.bucket_id=a.bucket_id and o.name=a.object_path
    and o.metadata->>'mimetype'=a.mime_type) then raise exception 'Upload missing or MIME mismatch'; end if;
  update ecoquest.photo_assets set state='ready',ready_at=now() where id=a.id returning * into a;
  return a;
end $$;

create function ecoquest.retire_photo(p_photo_id uuid) returns ecoquest.photo_assets
language plpgsql security definer set search_path = '' as $$
declare uid uuid := ecoquest_private.actor(); a ecoquest.photo_assets;
begin
  select * into strict a from ecoquest.photo_assets where id=p_photo_id for update;
  if a.uploaded_by<>uid or (a.bucket_id<>'ecoquest-avatars' and not ecoquest_private.is_admin()) then raise exception 'Not authorized' using errcode='42501'; end if;
  if a.state='retired' then return a; end if;
  if exists(select 1 from ecoquest.profiles where avatar_photo_id=a.id) or
     exists(select 1 from ecoquest.ecopoint_photos where photo_id=a.id) or
     exists(select 1 from ecoquest.rewards where photo_id=a.id) or
     exists(select 1 from ecoquest.reward_redemptions where photo_snapshot_id=a.id) then
    raise exception 'Photo is still referenced; retained for profile/catalog/history';
  end if;
  update ecoquest.photo_assets set state='retired',retired_at=now() where id=a.id returning * into a;
  return a;
end $$;

-- Used only by Storage RLS. Reservation BEFORE upload avoids deletion/attachment races.
create function ecoquest_private.can_upload_photo(p_bucket text,p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select ecoquest_private.is_active_user() and exists (
    select 1 from ecoquest.photo_assets a where a.bucket_id=p_bucket and a.object_path=p_path
      and a.uploaded_by=auth.uid() and a.state='pending'
      and (a.bucket_id='ecoquest-avatars' or ecoquest_private.is_admin()));
$$;
create function ecoquest_private.can_delete_photo(p_bucket text,p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select ecoquest_private.is_active_user() and exists (
    select 1 from ecoquest.photo_assets a where a.bucket_id=p_bucket and a.object_path=p_path
      and a.uploaded_by=auth.uid() and a.state='retired'
      and (a.bucket_id='ecoquest-avatars' or ecoquest_private.is_admin()));
$$;
create function ecoquest_private.can_read_photo(p_bucket text,p_path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select ecoquest_private.is_active_user() and exists (
    select 1 from ecoquest.photo_assets a where a.bucket_id=p_bucket and a.object_path=p_path and (
      a.uploaded_by=auth.uid() or ecoquest_private.is_admin() or
      (a.state='ready' and (
        (a.bucket_id='ecoquest-ecopoints' and exists(select 1 from ecoquest.ecopoint_photos p where p.photo_id=a.id)) or
        (a.bucket_id='ecoquest-rewards' and (
          exists(select 1 from ecoquest.rewards r where r.photo_id=a.id and r.active) or
          exists(select 1 from ecoquest.reward_redemptions d where d.photo_snapshot_id=a.id and d.user_id=auth.uid())
        ))
      ))
    ));
$$;
revoke execute on all functions in schema ecoquest from public, anon, authenticated, service_role;
revoke execute on all functions in schema ecoquest_private from public, anon, authenticated, service_role;
commit;
