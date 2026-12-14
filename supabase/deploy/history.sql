-- SOLO LECTURA. Ejecutar únicamente si preflight confirma que existe la tabla.
select version,name from supabase_migrations.schema_migrations order by version;
