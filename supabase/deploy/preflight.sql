-- SOLO LECTURA. Ejecutar con db query --read-only.
select version(), current_database(), current_user, now();
select nspname from pg_namespace
 where nspname not like 'pg_%' and nspname <> 'information_schema' order by 1;
select schemaname,tablename,tableowner,rowsecurity from pg_tables
 where schemaname not in ('pg_catalog','information_schema') order by 1,2;
select table_schema,table_name,column_name,data_type,is_nullable
 from information_schema.columns
 where table_schema in ('public','ecoquest','ecoquest_private','supabase_migrations') order by 1,2,ordinal_position;
select to_regclass('supabase_migrations.schema_migrations') as migration_history;
select count(*) as existing_auth_users from auth.users;
select id,public,file_size_limit,allowed_mime_types from storage.buckets order by id;
select bucket_id,count(*) as existing_objects from storage.objects group by bucket_id;
select schemaname,tablename,policyname,roles,cmd,qual,with_check from pg_policies
 where schemaname in ('public','ecoquest','ecoquest_private','storage') order by 1,2,3;
select n.nspname,p.proname,p.prosecdef from pg_proc p
 join pg_namespace n on n.oid=p.pronamespace
 where n.nspname in ('ecoquest','ecoquest_private') order by 1,2;
select n.nspname,c.relname,t.tgname from pg_trigger t
 join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace
 where not t.tgisinternal and n.nspname in ('ecoquest','ecoquest_private','auth','storage') order by 1,2,3;
select rolname,split_part(setting,'=',1) as setting_name,
 case when setting like 'pgrst.db_schemas=%' then split_part(setting,'=',2) else '[not collected]' end as exposed_schemas
 from pg_db_role_setting s join pg_roles r on r.oid=s.setrole
 cross join lateral unnest(s.setconfig) setting
 where setting like 'pgrst.db_schemas=%';
