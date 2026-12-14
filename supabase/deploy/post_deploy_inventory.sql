select jsonb_build_object(
 'checks',jsonb_build_object('invariant_1',(select count(*) from (select user_id,sum(delta) from ecoquest.point_entries group by user_id having sum(delta)<0) q),'invariant_2',(select count(*) from (select r.id from ecoquest.collection_requests r
  left join ecoquest.collection_activities a on a.request_id=r.id
  left join ecoquest.point_entries e on e.request_id=r.id
  where (r.status='completed' and (a.request_id is null or e.id is null))
    or (r.status<>'completed' and (a.request_id is not null or e.id is not null))) q),'invariant_3',(select count(*) from (select d.id from ecoquest.reward_redemptions d left join ecoquest.point_entries e on e.redemption_id=d.id
  where e.id is null or e.user_id<>d.user_id or e.delta<>-d.points_spent) q),'invariant_4',(select count(*) from (select s.id,s.capacity,count(r.id) from ecoquest.collection_slots s
  join ecoquest.collection_requests r on r.slot_id=s.id and r.status<>'cancelled'
  group by s.id having count(r.id)>s.capacity) q),'invariant_5',(select count(*) from (select id from ecoquest.rewards where stock<0) q),'invariant_6',(select count(*) from (select user_id,operation_id,count(*) from ecoquest.reward_redemptions
  where operation_id is not null group by user_id,operation_id having count(*)>1) q),'invariant_7',(select count(*) from (select a.id from ecoquest.photo_assets a left join storage.objects o on o.bucket_id=a.bucket_id and o.name=a.object_path
  where a.state='ready' and o.id is null) q),'invariant_8',(select count(*) from (select b.id from storage.buckets b where b.id in ('ecoquest-avatars','ecoquest-ecopoints','ecoquest-rewards') and b.public) q)),
 'tables',(select jsonb_agg(jsonb_build_object('schema',schemaname,'name',tablename,'rls',rowsecurity) order by schemaname,tablename) from pg_tables where schemaname in ('ecoquest','ecoquest_private')),
 'views',(select jsonb_agg(jsonb_build_object('name',c.relname,'options',c.reloptions)) from pg_class c join pg_namespace n on n.oid=c.relnamespace where c.relkind='v' and n.nspname='ecoquest'),
 'functions',(select jsonb_agg(jsonb_build_object('schema',n.nspname,'name',p.proname,'definer',p.prosecdef,'config',p.proconfig,'acl',p.proacl)) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('ecoquest','ecoquest_private')),
 'constraints',(select jsonb_agg(jsonb_build_object('schema',n.nspname,'table',c.relname,'name',k.conname,'type',k.contype,'definition',pg_get_constraintdef(k.oid))) from pg_constraint k join pg_class c on c.oid=k.conrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('ecoquest','ecoquest_private')),
 'indexes',(select jsonb_agg(jsonb_build_object('schema',schemaname,'name',indexname,'definition',indexdef)) from pg_indexes where schemaname in ('ecoquest','ecoquest_private')),
 'triggers',(select jsonb_agg(jsonb_build_object('schema',n.nspname,'table',c.relname,'name',t.tgname,'definition',pg_get_triggerdef(t.oid))) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname in ('ecoquest','ecoquest_private','auth','storage')),
 'grants',(select jsonb_agg(to_jsonb(g)) from information_schema.role_table_grants g where table_schema in ('ecoquest','ecoquest_private')),
 'column_grants',(select jsonb_agg(to_jsonb(g)) from information_schema.column_privileges g where table_schema in ('ecoquest','ecoquest_private')),
 'policies',(select jsonb_agg(to_jsonb(p)) from pg_policies p where schemaname in ('ecoquest','ecoquest_private','storage')),
 'history',(select jsonb_agg(jsonb_build_object('version',version,'name',name) order by version) from supabase_migrations.schema_migrations),
 'auth_users',(select count(*) from auth.users),
 'storage_objects',(select count(*) from storage.objects),
 'buckets',(select jsonb_agg(jsonb_build_object('id',id,'public',public,'size',file_size_limit,'mime',allowed_mime_types)) from storage.buckets)
) as verification;