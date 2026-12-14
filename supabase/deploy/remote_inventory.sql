-- Una sola sentencia: CLI 3.6 muestra solo un resultset de archivos multisentencia.
-- Ejecutar exclusivamente con --read-only.
select jsonb_build_object(
 'server_version',version(),
 'database',current_database(),
 'schemas',(select jsonb_agg(nspname order by nspname) from pg_namespace where nspname not like 'pg_%' and nspname<>'information_schema'),
 'tables',(select coalesce(jsonb_agg(jsonb_build_object('schema',schemaname,'table',tablename,'rls',rowsecurity) order by schemaname,tablename),'[]'::jsonb) from pg_tables where schemaname not in ('pg_catalog','information_schema')),
 'migration_history_exists',to_regclass('supabase_migrations.schema_migrations') is not null,
 'auth_users',(select count(*) from auth.users),
 'buckets',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'public',public,'size',file_size_limit,'mime',allowed_mime_types)),'[]'::jsonb) from storage.buckets),
 'storage_objects',(select count(*) from storage.objects),
 'application_functions',(select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('ecoquest','ecoquest_private')),
 'policies',(select coalesce(jsonb_agg(jsonb_build_object('schema',schemaname,'table',tablename,'policy',policyname,'roles',roles,'command',cmd,'using',qual,'check',with_check)),'[]'::jsonb) from pg_policies where schemaname in ('public','ecoquest','ecoquest_private','storage')),
 'exposed_schema_settings',(select coalesce(jsonb_agg(jsonb_build_object('role',rolname,'setting',setting)),'[]'::jsonb) from pg_db_role_setting s join pg_roles r on r.oid=s.setrole cross join lateral unnest(s.setconfig) setting where setting like 'pgrst.db_schemas=%')
) as inventory;
