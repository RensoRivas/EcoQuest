-- SOLO LECTURA: catálogos, permisos efectivos y agregados sin identidades/correos.
select jsonb_build_object(
 'required_reads',(select jsonb_agg(jsonb_build_object(
   'role',r.rolname,'schema','ecoquest','table',c.relname,'column',a.attname,
   'schema_usage',has_schema_privilege(r.oid,n.oid,'USAGE'),
   'table_select',has_table_privilege(r.oid,c.oid,'SELECT'),
   'column_select',has_column_privilege(r.oid,c.oid,a.attnum,'SELECT'),
   'column_update',has_column_privilege(r.oid,c.oid,a.attnum,'UPDATE'),
   'rls',c.relrowsecurity) order by r.rolname,c.relname,a.attname)
 from pg_roles r cross join pg_namespace n join pg_class c on c.relnamespace=n.oid
 join pg_attribute a on a.attrelid=c.oid
 where r.rolname in ('anon','authenticated','service_role') and n.nspname='ecoquest'
 and ((c.relname='profiles' and a.attname in ('id','display_name','status'))
 or (c.relname='user_roles' and a.attname in ('user_id','role')))),
 'policies',(select jsonb_agg(to_jsonb(p)) from pg_policies p
 where schemaname='ecoquest' and tablename in ('profiles','user_roles')),
 'provisioning',jsonb_build_object(
   'auth_users',(select count(*) from auth.users),
   'users_missing_profile',(select count(*) from auth.users u left join ecoquest.profiles p on p.id=u.id where p.id is null),
   'users_missing_role',(select count(*) from auth.users u left join ecoquest.user_roles r on r.user_id=u.id where r.user_id is null),
   'users_missing_point_account',(select count(*) from auth.users u left join ecoquest.point_accounts a on a.user_id=u.id where a.user_id is null))
) as auth_readiness;
