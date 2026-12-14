import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
import {auditDir,migrationsDir} from './runtime.mjs';

const logs=path.join(auditDir,'logs');
const names=await fs.readdir(logs);
async function latest(prefix,condition=()=>true) {
  const candidates=[];
  for(const file of names.filter(n=>n.startsWith(prefix)&&n.endsWith('.json'))) {
    const data=JSON.parse(await fs.readFile(path.join(logs,file),'utf8'));
    if(condition(data))candidates.push({file,data});
  }
  candidates.sort((a,b)=>a.file.localeCompare(b.file));
  if(!candidates.length)throw new Error(`No completed evidence: ${prefix}`);
  return candidates.at(-1);
}
const final=await latest('final-',x=>x.summary&&!x.fatal);
const baseline=await latest('baseline-',x=>x.summary&&!x.fatal);
const pending=JSON.parse(await fs.readFile(path.join(auditDir,'pending.json'),'utf8'));
const statics=JSON.parse((await fs.readFile(path.resolve(auditDir,'../review/static_review.json'),'utf8')).replace(/^\uFEFF/,''));
const comparison=JSON.parse(await fs.readFile(path.join(logs,'source_comparison.json'),'utf8'));
const hashes=[];
for(const file of (await fs.readdir(migrationsDir)).filter(f=>f.endsWith('.sql')).sort()){
  const current=await fs.readFile(path.join(migrationsDir,file));
  const original=await fs.readFile(path.join(auditDir,'original_migrations',file));
  hashes.push({file,sha256:crypto.createHash('sha256').update(current).digest('hex'),changed:!current.equals(original)});
}
const groups={};
for(const test of final.data.results){const group=test.id.replace(/\d+$/,'');groups[group]=(groups[group]??0)+1;}
const summary={
  database:final.data.version,environment:'isolated native PostgreSQL on 127.0.0.1, new persistent cluster per run',
  supabaseFullStack:false,remoteProjectContacted:false,remoteMigrationsApplied:false,
  appliedMigrations:final.data.migrations,baseline:baseline.data.summary,baselineEvidence:baseline.file,
  final:final.data.summary,finalEvidence:final.file,groups,
  concurrency:final.data.results.filter(t=>t.id.startsWith('CON')).map(t=>({id:t.id,result:t.result,evidence:t.evidence})),
  pendingCount:pending.length,pending,
  testedSupabaseBoundary:'SQL compatibility fixtures only; no GoTrue/PostgREST/Storage HTTP or real blobs',
  flutterSourceFilesCompared:statics.sourceFilesCompared,flutterSourceFilesChanged:statics.sourceFilesChanged,
  sourceComparison:comparison,
  authoredFlutterOrAndroidChanges:false,
  staticChecks:{passed:Object.values(statics.checks).filter(Boolean).length,failed:Object.values(statics.checks).filter(x=>!x).length,details:statics.checks},
  finalMigrationHashes:hashes,
  readyForRemoteDeployment:false,
  readiness:'SQL tests pass; full local Supabase integration is a release gate, not yet executed'
};
await fs.writeFile(path.join(auditDir,'summary.json'),JSON.stringify(summary,null,2));
await fs.writeFile(path.join(auditDir,'test_results.json'),JSON.stringify(final.data.results,null,2));
console.log(JSON.stringify({baseline:summary.baseline,final:summary.final,pending:pending.length,changedMigrations:hashes.filter(x=>x.changed).map(x=>x.file),groups},null,2));
