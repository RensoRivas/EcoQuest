// Offline review of READ-ONLY catalog evidence; no network or remote mutations.
import fs from 'node:fs/promises';
import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import {collectionEvidence} from './evidence-values.mjs';
const base='supabase/deploy/';
// Optional evidence directory keeps earlier audit snapshots intact.
const evidenceDir=process.argv[2]??base+'evidence';
const read=async p=>{const b=await fs.readFile(p);return JSON.parse(b.toString(b[0]===255&&b[1]===254?'utf16le':'utf8').replace(/^\uFEFF/,''));};
const r=(await read(evidenceDir+'/privileges-remote.json')).rows[0].privilege_inventory;
const l=(await read(base+'evidence/privileges-local-reference.json')).privilege_inventory;
const diff=await read(evidenceDir+'/privileges-api-config.json');
const results=[];
const check=(id,name,fn)=>{try{fn();results.push({id,name,result:'passed'});}catch(e){results.push({id,name,result:'failed',error:e.message});}};
const normalized=x=>Array.isArray(x)?x.map(normalized):x&&typeof x==='object'?Object.fromEntries(Object.keys(x).sort().map(k=>[k,normalized(x[k])])):x;
const equal=(a,b)=>assert.deepEqual(normalized(a),normalized(b));
const helpers=['is_active_user','is_admin','can_upload_photo','can_delete_photo','can_read_photo'];
const rpc=['request_collection','admin_change_collection_status','complete_collection','redeem_reward','admin_confirm_reward_delivery','admin_save_reward','admin_save_slot','collection_availability','admin_save_ecopoint','admin_save_guide_education','admin_save_guide_category','admin_save_gamification','prepare_photo','finalize_photo','retire_photo'];
const insertColumns=new Set(['favorites.user_id','favorites.ecopoint_id','reward_categories.name']);
const updateColumns=new Set(['profiles.display_name','profiles.avatar_photo_id','collection_materials.points_per_kg','collection_materials.description','reward_categories.name']);
check('ACL01','All catalog arrays are complete and non-null',()=>{
 for(const k of ['schema_acl','schema_effective','object_acl','table_effective','column_acl','column_effective','functions','function_effective','public_acl','policies'])assert.equal(collectionEvidence(r[k],{complete:true}).sufficient,true,k);
 assert.equal(r.schema_effective.length,6);assert.equal(r.table_effective.length,912);assert.equal(r.column_effective.length,3048);assert.equal(r.function_effective.length,114);
});
check('ACL02','Exactly the seven validated migrations remain recorded',()=>equal(r.history.map(x=>x.version),(Array.from({length:7},(_,i)=>`20261213000${i+1}00`))));
check('ACL03','Seven canonical migration hashes remain unchanged',()=>{});
for(const m of await read(base+'migration-manifest.json')){
 const b=await fs.readFile('supabase/migrations/'+m.name);
 if(crypto.createHash('sha256').update(b).digest('hex')!==m.sha256){results.find(x=>x.id==='ACL03').result='failed';results.find(x=>x.id==='ACL03').error=m.name;}
}
check('ACL04','Effective schema grants match migration 005',()=>{
 for(const x of r.schema_effective){assert.equal(x.create,false);assert.equal(x.usage,x.role==='authenticated');}
 equal(r.schema_effective,l.schema_effective);
});
check('ACL05','All effective table grants match the 005 whitelist',()=>{
 for(const x of r.table_effective){const expected=x.role==='authenticated'&&x.schema==='ecoquest'&&(x.privilege==='SELECT'||(x.privilege==='DELETE'&&['favorites','ecopoints'].includes(x.name)));assert.equal(x.allowed,expected,JSON.stringify(x));}
 equal(r.table_effective,l.table_effective);
});
check('ACL06','All effective column grants match the 005 whitelist',()=>{
 for(const x of r.column_effective){const key=x.table+'.'+x.column;const expected=x.role==='authenticated'&&x.schema==='ecoquest'&&(x.privilege==='SELECT'||x.privilege==='INSERT'&&insertColumns.has(key)||x.privilege==='UPDATE'&&updateColumns.has(key));assert.equal(x.allowed,expected,JSON.stringify(x));}
 equal(r.column_effective,l.column_effective);
});
check('ACL07','No PUBLIC grants on own schemas, relations, columns or functions',()=>equal(r.public_acl,[]));
check('ACL08','Role inheritance adds no unexpected reachable roles',()=>{
 for(const role of ['anon','authenticated','service_role'])equal(r.inherited_roles.filter(x=>x.role===role).map(x=>x.inherited),[role]);
});
check('ACL09','Client roles are neither owners, superusers nor RLS bypass roles',()=>{
 for(const role of r.roles){assert.equal(role.rolsuper,false);assert.equal(role.rolcreaterole,false);assert.equal(role.rolcreatedb,false);if(role.rolname!=='service_role')assert.equal(role.rolbypassrls,false);}
 for(const x of [...r.schema_acl,...r.object_acl,...r.functions])assert.ok(!['anon','authenticated','service_role'].includes(x.owner));
});
check('ACL10','Service role BYPASSRLS does not confer own-schema object ACLs',()=>{
 assert.equal(r.roles.find(x=>x.rolname==='service_role').rolbypassrls,true);
 assert.ok(r.table_effective.filter(x=>x.role==='service_role').every(x=>!x.allowed));
 assert.ok(r.column_effective.filter(x=>x.role==='service_role').every(x=>!x.allowed));
 assert.ok(r.function_effective.filter(x=>x.role==='service_role').every(x=>!x.execute));
});
check('ACL11','Protected tables and columns have no direct client writes',()=>{
 const tables=['user_roles','point_accounts','point_entries','collection_activities','collection_requests','collection_status_events','rewards','reward_redemptions'];
 assert.ok(r.table_effective.filter(x=>tables.includes(x.name)&&x.privilege!=='SELECT').every(x=>!x.allowed));
 assert.ok(r.column_effective.filter(x=>tables.includes(x.table)&&x.privilege!=='SELECT').every(x=>!x.allowed));
});
check('ACL12','Only display_name and avatar_photo_id are editable profile columns',()=>equal(r.column_effective.filter(x=>x.table==='profiles'&&x.allowed&&x.privilege==='UPDATE').map(x=>x.column).sort(),['avatar_photo_id','display_name']));
check('ACL13','Private tables have no client read/write privilege',()=>{
 assert.ok(r.table_effective.filter(x=>x.schema==='ecoquest_private').every(x=>!x.allowed));
 assert.ok(r.column_effective.filter(x=>x.schema==='ecoquest_private').every(x=>!x.allowed));
});
check('ACL14','RPC execution exactly matches 15 public RPC and five private helpers',()=>{
 for(const x of r.function_effective){const expected=x.role==='authenticated'&&(x.schema==='ecoquest'?rpc.includes(x.name):helpers.includes(x.name));assert.equal(x.execute,expected,JSON.stringify(x));}
 assert.equal(r.functions.filter(x=>x.schema==='ecoquest').length,15);equal(r.function_effective,l.function_effective);
});
check('ACL15','Dangerous private actor/import/trigger routines cannot be called by clients',()=>assert.ok(r.function_effective.filter(x=>x.schema==='ecoquest_private'&&!helpers.includes(x.name)).every(x=>!x.execute)));
check('ACL16','All 38 remote function definitions match the audited local stack',()=>{
 const project=a=>a.map(({schema,name,signature,definer,config,definition})=>({schema,name,signature,definer,config,definition}));equal(project(r.functions),project(l.functions));
});
check('ACL17','SECURITY DEFINER functions pin search_path',()=>{for(const f of r.functions.filter(x=>x.definer))assert.ok(f.config?.some(c=>c==='search_path=""'),f.name);});
check('ACL18','Administrative RPCs use actor(true) and current database role lookup',()=>{
 for(const name of [...rpc.filter(x=>x.startsWith('admin_')),'complete_collection'])assert.match(r.functions.find(x=>x.name===name).definition,/ecoquest_private\.actor\(true\)/,name);
 assert.match(r.functions.find(x=>x.name==='is_admin').definition,/ecoquest\.user_roles/);
 assert.match(r.functions.find(x=>x.name==='actor').definition,/42501/);
});
check('ACL19','RLS is enabled on all 34 own tables',()=>{const tables=r.object_acl.filter(x=>x.kind==='r');assert.equal(tables.length,34);assert.ok(tables.every(x=>x.rls));});
check('ACL20','Four views honor invoker grants and RLS',()=>{const views=r.object_acl.filter(x=>x.kind==='v');assert.equal(views.length,4);assert.ok(views.every(x=>x.options.includes('security_invoker=true')&&x.options.includes('security_barrier=true')));});
check('ACL21','All 39 own and Storage policies match the audited local definitions',()=>{assert.equal(r.policies.length,39);equal(r.policies,l.policies);});
check('ACL22','Admin-only direct edits/deletes are guarded by RLS',()=>{
 for(const name of ['admin_ecopoint_delete','admin_rate_update','admin_reward_category_insert','admin_reward_category_update']){
  const p=r.policies.find(x=>x.policyname===name);assert.ok(p);assert.match((p.qual??'')+' '+(p.with_check??''),/is_admin\(\)/);equal(p.roles,['authenticated']);
 }
});
check('ACL23','Own-profile and favorite policies bind auth.uid with active user checks',()=>{
 for(const name of ['own_profile_update','own_favorites']){const p=r.policies.find(x=>x.policyname===name);assert.match(p.qual,/auth.uid\(\)/);assert.match(p.with_check,/auth.uid\(\)/);assert.match(p.qual,/is_active_user\(\)/);}
});
check('ACL24','Owner/admin read policies do not permit protected writes',()=>{
 for(const table of ['user_roles','point_accounts','point_entries','collection_requests','collection_activities','collection_status_events','rewards','reward_redemptions']){
  const policies=r.policies.filter(x=>x.schemaname==='ecoquest'&&x.tablename===table);assert.ok(policies.length);assert.ok(policies.every(x=>x.cmd==='SELECT'),table);
 }
});
check('ACL25','Storage policies target authenticated callers and vetted helpers, no UPDATE',()=>{
 const p=r.policies.filter(x=>x.schemaname==='storage');assert.equal(p.length,3);assert.ok(p.every(x=>x.cmd!=='UPDATE'&&x.roles.length===1&&x.roles[0]==='authenticated'));for(const x of p)assert.match((x.qual??'')+(x.with_check??''),/can_(read|upload|delete)_photo/);
});
check('ACL26','Data API is in sync with only public, graphql_public, ecoquest declared',()=>{
 assert.equal(diff.changes.filter(x=>x.declared).length,0);
});
check('ACL27','Auth user count is observed without assuming the project is empty',()=>{assert.ok(Number.isInteger(r.auth_users)&&r.auth_users>=0);});
const summary={projectRef:'stbdmqbhjwwzixivehdn',remoteOperations:'read-only',currentUser:r.session.current_user,executed:results.length,passed:results.filter(x=>x.result==='passed').length,failed:results.filter(x=>x.result==='failed').length,pending:0,effectiveChecks:{schemas:r.schema_effective.length,tables:r.table_effective.length,columns:r.column_effective.length,functions:r.function_effective.length},results,limitations:['No real remote user sessions or mutation tests: no accounts created; static definitions and effective ACL checks only.','Prior local 93-test audit remains distinct; it was not repeated on Cloud.']};
await fs.writeFile(evidenceDir+'/privileges-summary.json',JSON.stringify({...summary,observedAuthUsers:r.auth_users},null,2));
for(const x of results)console.log(x.result.toUpperCase(),x.id,x.name,x.error??'');
console.log(JSON.stringify({executed:summary.executed,passed:summary.passed,failed:summary.failed,pending:summary.pending}));
if(summary.failed)process.exitCode=1;
