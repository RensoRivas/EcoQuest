import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
const base=path.resolve('supabase/audit/integration');
const state=JSON.parse((await fs.readFile(path.join(base,'current-stack.json'),'utf8')).replace(/^\uFEFF/,''));
const file=path.join(state.workdir,'supabase/config.jsonc');
const raw=await fs.readFile(file,'utf8');
// Strip JSONC comments while preserving quoted URL/string contents.
let clean='',quoted=false,escape=false,line=false,block=false;
for(let i=0;i<raw.length;i++){
  const c=raw[i],next=raw[i+1];
  if(line){if(c==='\n'){line=false;clean+='\n';}continue;}
  if(block){if(c==='*'&&next==='/'){block=false;i++;}continue;}
  if(quoted){clean+=c;if(escape)escape=false;else if(c==='\\')escape=true;else if(c==='"')quoted=false;continue;}
  if(c==='"'){quoted=true;clean+=c;}else if(c==='/'&&next==='/'){line=true;i++;}else if(c==='/'&&next==='*'){block=true;i++;}else clean+=c;
}
const config=JSON.parse(clean.replace(/,\s*([}\]])/g,'$1'));
function remap(value){if(!value||typeof value!=='object')return;for(const [key,child]of Object.entries(value)){if(typeof child==='number'&&child>=54320&&child<=54329)value[key]=child+1100;else remap(child);}}
remap(config);
config.api.schemas=['public','graphql_public']; // Expose ecoquest only AFTER creation.
config.api.auto_expose_new_tables=false;
config.db.seed.enabled=false;
config.auth.email.enable_confirmations=true;
config.auth.rate_limit.email_sent=1000;
config.auth.rate_limit.token_refresh=1000;
config.auth.email.max_frequency='1s';
config.analytics.enabled=false; // Optional log analytics, not Auth/REST/Storage.
config.edge_runtime.enabled=false; // No Edge Functions are part of this database design.
await fs.writeFile(file,JSON.stringify(config,null,2));
await fs.mkdir(path.join(base,'private'),{recursive:true});
await fs.mkdir(path.join(base,'evidence'),{recursive:true});
const paths=[];
async function walk(dir){for(const e of await fs.readdir(dir,{withFileTypes:true})){const f=path.join(dir,e.name);if(e.isDirectory())await walk(f);else paths.push(f);}}
await walk('lib');await walk('android/app/src');
paths.push('pubspec.yaml','pubspec.lock','android/app/build.gradle.kts');
const manifest=[];for(const p of paths){manifest.push({file:p,sha256:crypto.createHash('sha256').update(await fs.readFile(p)).digest('hex')});}
try{await fs.writeFile(path.join(base,'evidence','source-before.json'),JSON.stringify(manifest,null,2),{flag:'wx'});}catch(e){if(e.code!=='EEXIST')throw e;}
const migrations=[];
for(const name of (await fs.readdir('supabase/migrations')).filter(n=>n.endsWith('.sql')).sort())migrations.push({name,sha256:crypto.createHash('sha256').update(await fs.readFile(path.join('supabase/migrations',name))).digest('hex')});
try{await fs.writeFile(path.join(base,'evidence','migrations-before.json'),JSON.stringify(migrations,null,2),{flag:'wx'});}catch(e){if(e.code!=='EEXIST')throw e;}
console.log(JSON.stringify({project:config.project_id,apiPort:config.api.port,dbPort:config.db.port,mailPort:config.inbucket?.port,schemas:config.api.schemas,autoExpose:false,emailConfirmations:true,remoteLinked:false}));
