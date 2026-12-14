import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import {context,here,root,readJson,check} from './local.mjs';
const c=await context();
try {
  const source=await readJson(path.join(here,'evidence/source-before.json'));
  const migrations=await readJson(path.join(here,'evidence/migrations-before.json'));
  const hash=async p=>crypto.createHash('sha256').update(await fs.readFile(p)).digest('hex');
  const changedSource=[],changedMigrations=[];
  for(const f of source)if(await hash(path.join(root,f.file))!==f.sha256)changedSource.push(f.file);
  for(const f of migrations){
    if(await hash(path.join(root,'supabase/migrations',f.name))!==f.sha256)changedMigrations.push(f.name);
    assert.equal(await hash(path.join(c.workdir,'supabase/migrations',f.name)),f.sha256);
  }
  assert.equal(changedSource.length,0);assert.equal(changedMigrations.length,0);
  const catalog=(await c.owner.query(`select
    (select count(*) from pg_tables where schemaname in ('ecoquest','ecoquest_private')) tables,
    (select count(*) from pg_tables where schemaname in ('ecoquest','ecoquest_private') and not rowsecurity) tables_without_rls,
    (select count(*) from pg_views where schemaname='ecoquest') views,
    (select count(*) from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('ecoquest','ecoquest_private')) functions,
    (select count(*) from pg_policies where schemaname in ('ecoquest','ecoquest_private','storage')) policies,
    (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where not t.tgisinternal and n.nspname in ('ecoquest','ecoquest_private','auth','storage')) triggers`)).rows[0];
  assert.equal(Number(catalog.tables_without_rls),0);
  const buckets=check(await c.http('/storage/v1/bucket',{key:c.service,token:c.service})).filter(b=>b.id.startsWith('ecoquest-')).map(b=>({id:b.id,public:b.public,file_size_limit:b.file_size_limit,allowed_mime_types:b.allowed_mime_types}));
  assert.equal(buckets.length,3);
  for(const b of buckets){assert.equal(b.public,false);assert.equal(Number(b.file_size_limit),5242880);assert.deepEqual([...b.allowed_mime_types].sort(),['image/jpeg','image/png','image/webp'].sort());}
  const output={catalog,buckets,protectedSourceFiles:source.length,changedSource,checkedMigrations:migrations.length,changedMigrations,stagedCopiesMatch:true,api:c.api};
  await fs.writeFile(path.join(here,'evidence/final-verification.json'),JSON.stringify(output,null,2));
  console.log(JSON.stringify(output));
}finally{await c.owner.end();}
