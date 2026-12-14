-- READ-ONLY REVIEW QUERIES. NOT EXECUTED. Run only after approved deployment in staging.
-- Inspect as database owner; this does NOT test authenticated/anonymous API behavior.
select n.nspname, c.relname, c.relrowsecurity from pg_catalog.pg_class c
  join pg_catalog.pg_namespace n on n.oid=c.relnamespace
  where n.nspname in ('ecoquest','ecoquest_private') and c.relkind='r' order by 1,2;
select grantee,table_schema,table_name,privilege_type from information_schema.role_table_grants
  where table_schema in ('ecoquest','ecoquest_private') order by 1,2,3,4;
select grantee,table_name,column_name,privilege_type from information_schema.column_privileges
  where table_schema='ecoquest' order by 1,2,3;
select schemaname,tablename,policyname,roles,cmd,qual,with_check from pg_catalog.pg_policies
  where schemaname in ('ecoquest','ecoquest_private','storage') order by 1,2,3;
select n.nspname,p.proname,p.prosecdef,p.proconfig,p.proacl from pg_catalog.pg_proc p
  join pg_catalog.pg_namespace n on n.oid=p.pronamespace
  where n.nspname in ('ecoquest','ecoquest_private') order by 1,2;

-- Each following invariant query should return zero rows.
select user_id,sum(delta) from ecoquest.point_entries group by user_id having sum(delta)<0;
select r.id from ecoquest.collection_requests r
  left join ecoquest.collection_activities a on a.request_id=r.id
  left join ecoquest.point_entries e on e.request_id=r.id
  where (r.status='completed' and (a.request_id is null or e.id is null))
    or (r.status<>'completed' and (a.request_id is not null or e.id is not null));
select d.id from ecoquest.reward_redemptions d left join ecoquest.point_entries e on e.redemption_id=d.id
  where e.id is null or e.user_id<>d.user_id or e.delta<>-d.points_spent;
select s.id,s.capacity,count(r.id) from ecoquest.collection_slots s
  join ecoquest.collection_requests r on r.slot_id=s.id and r.status<>'cancelled'
  group by s.id having count(r.id)>s.capacity;
select id from ecoquest.rewards where stock<0;
select user_id,operation_id,count(*) from ecoquest.reward_redemptions
  where operation_id is not null group by user_id,operation_id having count(*)>1;
select a.id from ecoquest.photo_assets a left join storage.objects o on o.bucket_id=a.bucket_id and o.name=a.object_path
  where a.state='ready' and o.id is null;
select b.id from storage.buckets b where b.id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards') and b.public;
-- Review schema exposure in API settings manually; never expose ecoquest_private.
