-- DRAFT. Authentication role is Supabase 'authenticated'; app roles are in user_roles.
begin;
grant usage on schema ecoquest, ecoquest_private to authenticated;
grant execute on function ecoquest_private.is_active_user(), ecoquest_private.is_admin() to authenticated;
grant execute on function ecoquest_private.can_upload_photo(text,text), ecoquest_private.can_delete_photo(text,text) to authenticated;
grant execute on function ecoquest_private.can_read_photo(text,text) to authenticated;

-- Explicit table whitelist. New tables are NOT automatically granted access.
do $policies$
declare t text;
begin
  foreach t in array array[
    'waste_materials','material_groups','material_group_members','collection_materials',
    'collection_recommendations','ecopoints','ecopoint_acceptance','ecopoint_hours',
    'ecopoint_recommendations','ecopoint_photos','guide_education','guide_categories',
    'guide_accepted_waste','guide_warnings','collection_sectors','collection_slots',
    'gamification_settings','points_steps','gamification_levels','reward_categories'
  ] loop
    execute format('grant select on ecoquest.%I to authenticated',t);
    execute format('create policy authenticated_read on ecoquest.%I for select to authenticated using ((select ecoquest_private.is_active_user()))',t);
  end loop;
  foreach t in array array['collection_requests','point_accounts','point_entries','reward_redemptions'] loop
    execute format('grant select on ecoquest.%I to authenticated',t);
    execute format('create policy owner_or_admin_read on ecoquest.%I for select to authenticated using ((select ecoquest_private.is_active_user()) and (user_id=(select auth.uid()) or (select ecoquest_private.is_admin())))',t);
  end loop;
end $policies$;

grant select on ecoquest.profiles, ecoquest.user_roles to authenticated;
create policy profile_read on ecoquest.profiles for select to authenticated
  using (id=(select auth.uid()) or (select ecoquest_private.is_admin()));
create policy role_read on ecoquest.user_roles for select to authenticated
  using (user_id=(select auth.uid()) or (select ecoquest_private.is_admin()));
-- No INSERT/DELETE on profiles; no DML at all on user_roles, including for app admins.
grant update(display_name,avatar_photo_id) on ecoquest.profiles to authenticated;
create policy own_profile_update on ecoquest.profiles for update to authenticated
  using ((select ecoquest_private.is_active_user()) and id=(select auth.uid()))
  with check ((select ecoquest_private.is_active_user()) and id=(select auth.uid()));

grant select on ecoquest.collection_activities, ecoquest.collection_status_events to authenticated;
create policy activity_read on ecoquest.collection_activities for select to authenticated
  using ((select ecoquest_private.is_active_user()) and exists (
    select 1 from ecoquest.collection_requests r where r.id=request_id and
      (r.user_id=(select auth.uid()) or (select ecoquest_private.is_admin()))));
create policy status_event_read on ecoquest.collection_status_events for select to authenticated
  using ((select ecoquest_private.is_active_user()) and exists (
    select 1 from ecoquest.collection_requests r where r.id=request_id and
      (r.user_id=(select auth.uid()) or (select ecoquest_private.is_admin()))));

grant select on ecoquest.photo_assets to authenticated;
create policy photo_metadata_read on ecoquest.photo_assets for select to authenticated
  using (ecoquest_private.can_read_photo(bucket_id,object_path));
grant select on ecoquest.rewards to authenticated;
create policy reward_read on ecoquest.rewards for select to authenticated
  using ((select ecoquest_private.is_active_user()) and (active or (select ecoquest_private.is_admin())));

grant select,delete on ecoquest.favorites to authenticated;
grant insert(user_id,ecopoint_id) on ecoquest.favorites to authenticated;
create policy own_favorites on ecoquest.favorites for all to authenticated
  using ((select ecoquest_private.is_active_user()) and user_id=(select auth.uid()))
  with check ((select ecoquest_private.is_active_user()) and user_id=(select auth.uid()));
grant delete on ecoquest.ecopoints to authenticated;
create policy admin_ecopoint_delete on ecoquest.ecopoints for delete to authenticated
  using ((select ecoquest_private.is_admin()));
grant update(points_per_kg,description) on ecoquest.collection_materials to authenticated;
create policy admin_rate_update on ecoquest.collection_materials for update to authenticated
  using ((select ecoquest_private.is_admin())) with check ((select ecoquest_private.is_admin()));
grant insert(name),update(name) on ecoquest.reward_categories to authenticated;
create policy admin_reward_category_insert on ecoquest.reward_categories for insert to authenticated
  with check ((select ecoquest_private.is_admin()));
create policy admin_reward_category_update on ecoquest.reward_categories for update to authenticated
  using ((select ecoquest_private.is_admin())) with check ((select ecoquest_private.is_admin()));

-- Only these existing, reviewed RPCs are executable; never grant all future functions.
grant execute on function ecoquest.request_collection(text,text,uuid,text,numeric,numeric) to authenticated;
grant execute on function ecoquest.admin_change_collection_status(uuid,ecoquest.collection_status,text) to authenticated;
grant execute on function ecoquest.complete_collection(uuid,numeric) to authenticated;
grant execute on function ecoquest.redeem_reward(uuid,bigint,text) to authenticated;
grant execute on function ecoquest.admin_confirm_reward_delivery(uuid) to authenticated;
grant execute on function ecoquest.admin_save_reward(uuid,bigint,text,text,uuid,bigint,integer,uuid,boolean,boolean) to authenticated;
grant execute on function ecoquest.admin_save_slot(uuid,uuid,date,integer,integer,integer,boolean) to authenticated;
grant execute on function ecoquest.collection_availability(date,date,uuid) to authenticated;
grant execute on function ecoquest.admin_save_ecopoint(uuid,bigint,text,text,numeric,numeric,text,text,boolean,boolean,jsonb,jsonb,jsonb,uuid) to authenticated;
grant execute on function ecoquest.admin_save_guide_education(bigint,text,text) to authenticated;
grant execute on function ecoquest.admin_save_guide_category(text,bigint,text,text,jsonb,jsonb) to authenticated;
grant execute on function ecoquest.admin_save_gamification(bigint,text,text,jsonb,jsonb) to authenticated;
grant execute on function ecoquest.prepare_photo(text,text),ecoquest.finalize_photo(uuid),ecoquest.retire_photo(uuid) to authenticated;

-- Views honor the INVOKER's table grants and RLS (PostgreSQL 15+).
create view ecoquest.collection_request_details with (security_invoker=true,security_barrier=true) as
  select r.*,s.start_minute,s.end_minute,s.sector_id,
    a.weight_kg,a.applied_rate as validated_rate,a.awarded_points,a.validated_at,a.validated_by
  from ecoquest.collection_requests r join ecoquest.collection_slots s on s.id=r.slot_id
  left join ecoquest.collection_activities a on a.request_id=r.id;

create view ecoquest.points_summary with (security_invoker=true,security_barrier=true) as
  select acc.user_id,
    coalesce(e.available,0) as available,
    coalesce(e.historical,0) as historical,
    coalesce(e.redeemed,0) as redeemed,
    coalesce(e.weekly_points,0) as weekly_points,
    coalesce(a.validated_activities,0) as validated_activities,
    coalesce(a.weight_kg,0) as weight_kg,
    (select count(*) from ecoquest.collection_requests r where r.user_id=acc.user_id
      and r.status in ('pending','confirmed','onTheWay')) as in_process,
    (select l.name from ecoquest.gamification_levels l where l.minimum_points<=coalesce(e.historical,0)
      order by l.minimum_points desc limit 1) as level_name,
    (select l.minimum_points from ecoquest.gamification_levels l where l.minimum_points<=coalesce(e.historical,0)
      order by l.minimum_points desc limit 1) as level_minimum_points,
    (select l.name from ecoquest.gamification_levels l where l.minimum_points>coalesce(e.historical,0)
      order by l.minimum_points limit 1) as next_level_name,
    (select l.minimum_points from ecoquest.gamification_levels l where l.minimum_points>coalesce(e.historical,0)
      order by l.minimum_points limit 1) as next_level_points
  from ecoquest.point_accounts acc
  left join lateral (
    select sum(pe.delta) as available,
      sum(case when pe.kind in ('collection_credit','legacy_credit') then pe.delta else 0 end) as historical,
      -sum(case when pe.delta<0 then pe.delta else 0 end) as redeemed,
      sum(case when pe.kind='collection_credit' and pe.created_at>=now()-interval '7 days' then pe.delta else 0 end) as weekly_points
    from ecoquest.point_entries pe where pe.user_id=acc.user_id
  ) e on true
  left join lateral (
    select count(*) as validated_activities,sum(ca.weight_kg) as weight_kg
      from ecoquest.collection_activities ca join ecoquest.collection_requests r on r.id=ca.request_id
      where r.user_id=acc.user_id
  ) a on true;

create view ecoquest.points_movement_history with (security_invoker=true,security_barrier=true) as
  select e.id,e.user_id,e.kind,e.delta,e.created_at,e.description,
    e.request_id,r.code as request_code,r.material_code,r.address,r.slot_id,
    a.weight_kg,a.applied_rate,a.validated_at,
    e.redemption_id,d.code as redemption_code,d.title_snapshot,d.photo_snapshot_id,d.delivered_at
  from ecoquest.point_entries e
  left join ecoquest.collection_requests r on r.id=e.request_id
  left join ecoquest.collection_activities a on a.request_id=r.id
  left join ecoquest.reward_redemptions d on d.id=e.redemption_id;

revoke all on ecoquest.collection_request_details,ecoquest.points_summary,ecoquest.points_movement_history
  from public,anon,authenticated,service_role;
grant select on ecoquest.collection_request_details,ecoquest.points_summary,ecoquest.points_movement_history to authenticated;

-- Pending/cancelled activities belong in the UI history, NOT in the points ledger.
create view ecoquest.activity_history with (security_invoker=true,security_barrier=true) as
  select case when e.request_id is not null then 'collection:'||e.request_id::text
         when e.redemption_id is not null then 'redemption:'||e.redemption_id::text else 'entry:'||e.id::text end as id,
    e.user_id,case when e.request_id is not null then 'collection' when e.redemption_id is not null then 'redemption' else 'legacy' end as activity_type,
    e.created_at as occurred_at,e.delta as points,r.status,r.material_code,
    coalesce(r.code,d.code) as code,e.description as title,e.request_id,e.redemption_id,d.photo_snapshot_id
  from ecoquest.point_entries e left join ecoquest.collection_requests r on r.id=e.request_id
  left join ecoquest.reward_redemptions d on d.id=e.redemption_id
  union all
  select 'collection:'||r.id::text,r.user_id,'collection',r.created_at,0::bigint,r.status,r.material_code,
    r.code,'Reciclaje de '||lower(m.name),r.id,null::uuid,null::uuid
  from ecoquest.collection_requests r join ecoquest.waste_materials m on m.code=r.material_code
  where r.status<>'completed';
revoke all on ecoquest.activity_history from public,anon,authenticated,service_role;
grant select on ecoquest.activity_history to authenticated;
commit;
