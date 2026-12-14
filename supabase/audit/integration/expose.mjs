import fs from 'node:fs/promises';
import path from 'node:path';
import {context,here,readJson} from './local.mjs';
const c=await context();
try{
  const configPath=path.join(c.workdir,'supabase/config.jsonc');
  const config=await readJson(configPath);config.api.schemas=['public','graphql_public','ecoquest'];
  await fs.writeFile(configPath,JSON.stringify(config,null,2));
  await c.owner.query("alter role authenticator set pgrst.db_schemas = 'public,graphql_public,ecoquest'");
  await c.owner.query("notify pgrst,'reload config'; notify pgrst,'reload schema'");
  const tables=(await c.owner.query("select schemaname,count(*)::int as count from pg_tables where schemaname in ('ecoquest','ecoquest_private') group by schemaname")).rows;
  const history=(await c.owner.query('select version,name from supabase_migrations.schema_migrations order by version')).rows;
  const version=(await c.owner.query('select version()')).rows[0].version;
  await fs.writeFile(path.join(here,'evidence','schema-created.json'),JSON.stringify({tables,history,version,exposedSchemas:config.api.schemas,internalSchemaExposed:false},null,2));
  console.log(JSON.stringify({tables,migrationHistoryCount:history.length,version,exposedSchemas:config.api.schemas}));
}finally{await c.owner.end();}
