select jsonb_build_object(
 'api_table_grants',(select coalesce(jsonb_agg(jsonb_build_object('owner',r.rolname,'schema',n.nspname,'grantee',g.rolname,'privilege',a.privilege_type)),'[]'::jsonb)
 from pg_default_acl d join pg_roles r on r.oid=d.defaclrole
 left join pg_namespace n on n.oid=d.defaclnamespace
 cross join lateral aclexplode(d.defaclacl) a left join pg_roles g on g.oid=a.grantee
 where d.defaclobjtype='r' and (n.nspname='public' or d.defaclnamespace=0)
 and g.rolname in ('anon','authenticated','service_role')),
 'event_triggers',(select coalesce(jsonb_agg(jsonb_build_object('name',evtname,'event',evtevent,'enabled',evtenabled,'function',evtfoid::regproc::text,'tags',evttags)),'[]'::jsonb) from pg_event_trigger)
) as configuration;
