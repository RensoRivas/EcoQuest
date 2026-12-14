// Verificación local de evidencias de consultas remotas exclusivamente de lectura.
import fs from 'node:fs/promises';
import assert from 'node:assert/strict';
const base='supabase/deploy/evidence/auth-readiness-20261213/';
const read=async p=>{const b=await fs.readFile(p);return JSON.parse(b.toString(b[0]===255&&b[1]===254?'utf16le':'utf8').replace(/^\uFEFF/,''));};
const a=(await read(base+'auth-reads.json')).rows[0].auth_readiness;
const acl=await read(base+'privileges-summary.json');
const required=new Set(['profiles.id','profiles.display_name','profiles.status','user_roles.user_id','user_roles.role']);
const results=[];
function check(id,name,fn){try{fn();results.push({id,name,result:'passed'});}catch(e){results.push({id,name,result:'failed',error:e.message});}}
check('AUTHREAD01','Authenticated can read all five fields used by Flutter',()=>{
 const rows=a.required_reads.filter(x=>x.role==='authenticated');assert.equal(rows.length,5);
 assert.deepEqual(new Set(rows.map(x=>x.table+'.'+x.column)),required);
 assert.ok(rows.every(x=>x.schema_usage&&x.table_select&&x.column_select&&x.rls));
});
check('AUTHREAD02','Anon has no own-schema identity/role reads',()=>assert.ok(a.required_reads.filter(x=>x.role==='anon').every(x=>!x.schema_usage&&!x.table_select&&!x.column_select)));
check('AUTHREAD03','Service role matches the restrictive schema ACL design',()=>assert.ok(a.required_reads.filter(x=>x.role==='service_role').every(x=>!x.schema_usage&&!x.table_select&&!x.column_select)));
check('AUTHREAD04','Authenticated cannot update identity, account status or role columns',()=>assert.ok(a.required_reads.filter(x=>x.role==='authenticated'&&!(x.table==='profiles'&&x.column==='display_name')).every(x=>!x.column_update)));
check('AUTHREAD05','Profile and role SELECT policies restrict access to owner or admin',()=>{
 for(const table of ['profiles','user_roles']){
  const p=a.policies.filter(x=>x.tablename===table&&x.cmd==='SELECT');assert.equal(p.length,1);
  assert.deepEqual(p[0].roles,['authenticated']);assert.match(p[0].qual,/auth.uid\(\)/);assert.match(p[0].qual,/is_admin\(\)/);
 }
});
check('AUTHREAD06','Existing Auth users have provisioned profile, role and points account',()=>{
 assert.equal(a.provisioning.auth_users,acl.observedAuthUsers);
 for(const key of ['users_missing_profile','users_missing_role','users_missing_point_account'])assert.equal(a.provisioning[key],0);
});
const summary={projectRef:'stbdmqbhjwwzixivehdn',readOnly:true,acl:{passed:acl.passed,failed:acl.failed},authReads:{executed:results.length,passed:results.filter(x=>x.result==='passed').length,failed:results.filter(x=>x.result==='failed').length},observedAuthUsers:a.provisioning.auth_users,results,realUserJwtTestExecuted:false,invitationConsumed:false,appLaunched:false};
await fs.writeFile(base+'auth-readiness-summary.json',JSON.stringify(summary,null,2));
console.log(JSON.stringify(summary));if(summary.authReads.failed||acl.failed)process.exitCode=1;
