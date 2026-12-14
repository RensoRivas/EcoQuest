// Analiza solo evidencias locales; no conecta a servicios ni ejecuta SQL.
import fs from 'node:fs/promises';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import {filterEvidence} from './evidence-values.mjs';
const base='supabase/deploy/';
const read=async p=>{const b=await fs.readFile(p);return b.toString(b[0]===255&&b[1]===254?'utf16le':'utf8').replace(/^\uFEFF/,'');};
const json=async p=>JSON.parse(await read(p));
const v=(await json(base+'evidence/post-deploy-inventory.json')).rows[0].verification;
// information_schema can be filtered by the querying role. Its null aggregate is
// insufficient evidence, not a verified absence of permissions. Keep history intact.
const informationSchemaEvidence={
 tables:filterEvidence(v.grants,g=>['user_roles','point_entries','point_accounts','rewards','collection_activities'].includes(g.table_name)),
 columns:filterEvidence(v.column_grants,()=>true)
};
assert.equal(v.tables.length,34);assert.ok(v.tables.every(t=>t.rls));
assert.equal(v.views.length,4);assert.ok(v.views.every(t=>t.options.includes('security_invoker=true')));
assert.equal(v.functions.length,38);assert.equal(v.policies.length,39);
assert.equal(v.history.length,7);assert.ok(Object.values(v.checks).every(n=>n===0));
assert.equal(v.auth_users,0);assert.equal(v.storage_objects,0);
assert.equal(v.buckets.length,3);
for(const b of v.buckets){assert.equal(b.public,false);assert.equal(b.size,5242880);assert.deepEqual([...b.mime].sort(),['image/jpeg','image/png','image/webp'].sort());}
const diff=await json(base+'evidence/api-after-diff.json');assert.equal(diff.changes.filter(c=>c.declared).length,0);
const before=(await json(base+'evidence/predeploy-default-privileges.json')).rows[0].configuration.api_table_grants;
const after=(await json(base+'evidence/postdeploy-default-privileges.json')).rows[0].configuration.api_table_grants;
assert.deepEqual(after,before);
assert.equal(after.filter(g=>g.owner==='postgres'&&['SELECT','INSERT','UPDATE','DELETE'].includes(g.privilege)).length,0);
const digest=b=>crypto.createHash('sha256').update(b).digest('hex');
const migrations=await json(base+'migration-manifest.json');
for(const m of migrations)assert.equal(digest(await fs.readFile('supabase/migrations/'+m.name)),m.sha256);
const source=await json('supabase/audit/integration/evidence/source-before.json');
for(const f of source)assert.equal(digest(await fs.readFile(f.file)),f.sha256);
const backupDir=base+'private/predeploy-20261213/';
const files=['ddl.sql','config-workdir/supabase/config.jsonc','config-preview.log'];
const backups=[];
for(const file of files){const b=await fs.readFile(backupDir+file);assert.ok(b.length>0);backups.push({file,bytes:b.length,sha256:digest(b)});}
const output={projectRef:'stbdmqbhjwwzixivehdn',deploymentApplied:true,finalReview:'paused',migrations:7,tables:34,tablesWithRls:34,views:4,functions:38,policies:39,triggers:v.triggers.length,constraints:v.constraints.length,indexes:v.indexes.length,invariants:{executed:8,passed:8,failed:0},pending:['Final table/column privilege review: information_schema returned null; inspect pg_catalog ACLs in a subsequent authorized read-only review'],localProcessingErrors:1,remoteSqlErrorsObserved:0,users:0,storageObjects:0,privateBuckets:3,apiDeclaredDifferencesAfter:0,automaticTableCrudGrantsForPostgres:0,defaultTableGrantsUnchanged:true,protectedSourceFiles:source.length,changedMigrations:0,changedProtectedSource:0,backups,fullRestoreTested:false};
output.informationSchemaEvidence=informationSchemaEvidence;
try {
 const aclReview=await json(base+'evidence/privileges-summary.json');
 if(aclReview.projectRef===output.projectRef&&aclReview.failed===0&&aclReview.pending===0&&aclReview.passed===27){
  output.finalReview='complete';output.pending=[];
  output.previousLocalProcessingErrors=output.localProcessingErrors;
  output.localProcessingErrors=0;
  output.privilegesReview={executed:aclReview.executed,passed:aclReview.passed,failed:aclReview.failed,evidence:'privileges-summary.json'};
 }
}catch(e){if(e.code!=='ENOENT')throw e;}
// Do not overwrite the historical deployment report or the newer ACL review.
await fs.writeFile(base+'evidence/deployment-summary-reprocessed.json',JSON.stringify(output,null,2));
console.log(JSON.stringify(output));
