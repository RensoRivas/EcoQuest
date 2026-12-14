-- SOLO LECTURA; ejecutar con db query --read-only. No lee datos personales.
with roles as (
 select oid,rolname,rolsuper,rolinherit,rolbypassrls,rolcreaterole,rolcreatedb
 from pg_roles where rolname in ('anon','authenticated','service_role')
), objects as (
 select c.*,n.nspname from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname in ('ecoquest','ecoquest_private') and c.relkind in ('r','v','S')
), functions as (
 select p.*,n.nspname from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname in ('ecoquest','ecoquest_private')
)
select jsonb_build_object(
 'session',jsonb_build_object('current_user',current_user,'session_user',session_user,'server',version()),
 'roles',(select jsonb_agg(to_jsonb(r) - 'oid' order by rolname) from roles r),
 'memberships',(select coalesce(jsonb_agg(jsonb_build_object('member',m.rolname,'role',g.rolname,'admin_option',a.admin_option,'inherit_option',a.inherit_option,'set_option',a.set_option) order by m.rolname,g.rolname),'[]'::jsonb) from pg_auth_members a join pg_roles m on m.oid=a.member join pg_roles g on g.oid=a.roleid),
 'inherited_roles',(select jsonb_agg(jsonb_build_object('role',r.rolname,'inherited',p.rolname,'usage',pg_has_role(r.oid,p.oid,'USAGE'),'member',pg_has_role(r.oid,p.oid,'MEMBER')) order by r.rolname,p.rolname) from roles r cross join pg_roles p where pg_has_role(r.oid,p.oid,'MEMBER')),
 'schema_acl',(select jsonb_agg(jsonb_build_object('schema',n.nspname,'owner',pg_get_userbyid(n.nspowner),'raw_acl',n.nspacl,'resolved_acl',coalesce(n.nspacl,acldefault('n',n.nspowner))) order by n.nspname) from pg_namespace n where n.nspname in ('ecoquest','ecoquest_private')),
 'schema_effective',(select jsonb_agg(jsonb_build_object('role',r.rolname,'schema',n.nspname,'usage',has_schema_privilege(r.oid,n.oid,'USAGE'),'create',has_schema_privilege(r.oid,n.oid,'CREATE')) order by r.rolname,n.nspname) from roles r cross join pg_namespace n where n.nspname in ('ecoquest','ecoquest_private')),
 'object_acl',(select jsonb_agg(jsonb_build_object('schema',o.nspname,'name',o.relname,'kind',o.relkind,'owner',pg_get_userbyid(o.relowner),'rls',o.relrowsecurity,'force_rls',o.relforcerowsecurity,'options',o.reloptions,'raw_acl',o.relacl,'resolved_acl',coalesce(o.relacl,acldefault(case when o.relkind='S' then 'S'::"char" else 'r'::"char" end,o.relowner))) order by o.nspname,o.relname) from objects o),
 'table_effective',(select jsonb_agg(jsonb_build_object('role',r.rolname,'schema',o.nspname,'name',o.relname,'privilege',p,'allowed',has_table_privilege(r.oid,o.oid,p)) order by r.rolname,o.nspname,o.relname,p) from roles r cross join objects o cross join unnest(array['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER','MAINTAIN']) p where o.relkind in ('r','v')),
 'column_acl',(select jsonb_agg(jsonb_build_object('schema',o.nspname,'table',o.relname,'column',a.attname,'raw_acl',a.attacl) order by o.nspname,o.relname,a.attnum) from objects o join pg_attribute a on a.attrelid=o.oid where o.relkind in ('r','v') and a.attnum>0 and not a.attisdropped),
 'column_effective',(select jsonb_agg(jsonb_build_object('role',r.rolname,'schema',o.nspname,'table',o.relname,'column',a.attname,'privilege',p,'allowed',has_column_privilege(r.oid,o.oid,a.attnum,p)) order by r.rolname,o.nspname,o.relname,a.attnum,p) from roles r cross join objects o join pg_attribute a on a.attrelid=o.oid cross join unnest(array['SELECT','INSERT','UPDATE','REFERENCES']) p where o.relkind in ('r','v') and a.attnum>0 and not a.attisdropped),
 'functions',(select jsonb_agg(jsonb_build_object('schema',p.nspname,'name',p.proname,'signature',oidvectortypes(p.proargtypes),'owner',pg_get_userbyid(p.proowner),'raw_acl',p.proacl,'resolved_acl',coalesce(p.proacl,acldefault('f',p.proowner)),'definer',p.prosecdef,'config',p.proconfig,'definition',pg_get_functiondef(p.oid)) order by p.nspname,p.proname,oidvectortypes(p.proargtypes)) from functions p),
 'function_effective',(select jsonb_agg(jsonb_build_object('role',r.rolname,'schema',p.nspname,'name',p.proname,'signature',oidvectortypes(p.proargtypes),'execute',has_function_privilege(r.oid,p.oid,'EXECUTE')) order by r.rolname,p.nspname,p.proname,oidvectortypes(p.proargtypes)) from roles r cross join functions p),
 'public_acl',(select coalesce(jsonb_agg(to_jsonb(x)),'[]'::jsonb) from (
 select 'schema' as kind,n.nspname as schema,n.nspname as object,a.privilege_type,a.is_grantable from pg_namespace n cross join lateral aclexplode(coalesce(n.nspacl,acldefault('n',n.nspowner))) a where n.nspname in ('ecoquest','ecoquest_private') and a.grantee=0
 union all select 'relation',o.nspname,o.relname,a.privilege_type,a.is_grantable from objects o cross join lateral aclexplode(coalesce(o.relacl,acldefault(case when o.relkind='S' then 'S'::"char" else 'r'::"char" end,o.relowner))) a where a.grantee=0
 union all select 'column',o.nspname,o.relname||'.'||c.attname,a.privilege_type,a.is_grantable from objects o join pg_attribute c on c.attrelid=o.oid cross join lateral aclexplode(c.attacl) a where c.attnum>0 and not c.attisdropped and a.grantee=0
 union all select 'function',p.nspname,p.proname,a.privilege_type,a.is_grantable from functions p cross join lateral aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a where a.grantee=0
 ) x),
 'policies',(select jsonb_agg(to_jsonb(p) order by schemaname,tablename,policyname) from pg_policies p where schemaname in ('ecoquest','ecoquest_private') or (schemaname='storage' and policyname like 'ecoquest_%')),
 'history',(select jsonb_agg(jsonb_build_object('version',version,'name',name) order by version) from supabase_migrations.schema_migrations),
 'auth_users',(select count(*) from auth.users)
) as privilege_inventory;
