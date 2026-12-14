// Local publication audit. Never prints secret values; never connects to Cloud.
import fs from 'node:fs/promises';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
import {inflateRawSync} from 'node:zlib';
const root=process.cwd();
const gitDir=path.join(root,'.publication-work/ignore-check.git');
const outputDir=path.join(root,'docs/publication');
function git(args){const r=spawnSync('git',['-c','core.excludesFile=NUL','--git-dir='+gitDir,'--work-tree='+root,...args],{encoding:'utf8'});if(r.status!==0)throw Error('Local ignore preview failed');return r.stdout;}
const candidates=git(['ls-files','--others','--exclude-standard','-z']).split('\0').filter(Boolean);
const publicSet=new Set(candidates);
const findings=[],publicIdentifiers=[],syntheticFixtures=[],skipped=[];
const textExtensions=new Set(['.dart','.md','.txt','.json','.jsonc','.jsonl','.yaml','.yml','.sql','.mjs','.js','.ts','.xml','.properties','.kts','.gradle','.env','.log','.sh','.ps1','.toml','.example','.gitignore','.lock','.swift','.cc','.h','.cmake','.plist','.pbxproj','.xcconfig']);
let filesScanned=0,archivesScanned=0;
function decode(b){return b.toString(b[0]===255&&b[1]===254?'utf16le':'utf8').replace(/^\uFEFF/,'');}
function add(file,line,kind,isPublic){findings.push({file,line,kind,publishCandidate:isPublic,secretValue:'[REDACTED]'});}
function scan(text,file,isPublic){
 filesScanned++;
 const lines=text.split('\n');
 for(let i=0;i<lines.length;i++){
  const line=lines[i];
  for(const [kind,re] of [
   ['supabase_secret_key',/sb_secret_[A-Za-z0-9_-]{12,}/g],
   ['supabase_personal_access_token',/sbp_[A-Za-z0-9_-]{20,}/g],
   ['brevo_api_key',/xkeysib-[A-Za-z0-9-]{20,}/g],
   ['brevo_smtp_key',/xsmtpsib-[A-Za-z0-9-]{20,}/g],
   ['github_access_token',/gh[pousr]_[A-Za-z0-9]{20,}/g],
   ['github_fine_grained_token',/github_pat_[A-Za-z0-9_]{20,}/g],
   ['private_key',/-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----/g],
   ['credential_in_database_url',/postgres(?:ql)?:\/\/[^\s"'/:]+:[^\s"'@]+@[^\s"']+/g]
  ])if(re.test(line))add(file,i+1,kind,isPublic);
  for(const match of line.matchAll(/eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]{10,}/g)){
   try{const p=JSON.parse(Buffer.from(match[0].split('.')[1],'base64url'));if(p.role==='anon')publicIdentifiers.push({file,line:i+1,kind:'legacy_anon_jwt',publishCandidate:isPublic});else add(file,i+1,p.role==='service_role'?'service_role_jwt':'session_or_other_signed_jwt',isPublic);}catch{add(file,i+1,'jwt_candidate_manual_review',isPublic);}
  }
  if(/sb_publishable_[A-Za-z0-9_-]{12,}/.test(line))publicIdentifiers.push({file,line:i+1,kind:'supabase_publishable_key',publishCandidate:isPublic});
  if(!/\.jsonc?$/.test(file)){
   const assignment=/["']?\b([A-Za-z_]*(?:password|smtp_pass|token|api_key|secret)[A-Za-z_]*)["']?\s*[:=]\s*(?:"([^"\r\n]{8,})"|'([^'\r\n]{8,})'|([A-Za-z0-9_+\/-]{16,}))/ig;
   for(const match of line.matchAll(assignment)){
    const value=match[2]??match[3]??match[4];
    if(/REDACTED|test-only|placeholder|REPLACE|REEMPLAZAR|^env\(|^sb_publishable_|^\*+$/i.test(value))continue;
    if(/^(test|integration_test)\//.test(file))continue; // Synthetic test literals; known secret formats above still block.
    if(file==='supabase/audit/integration/run-http.mjs'&&line.includes('failStatus(')&&line.includes('/auth/v1/token?grant_type=password')){
     syntheticFixtures.push({file,line:i+1,reason:'Deliberately wrong password in a negative local Auth test'});continue;
    }
    // Ignore expressions rather than literal values in unquoted source code.
    if(match[4]&&!path.basename(file).startsWith('.env'))continue;
    add(file,i+1,'credential_assignment:'+match[1].toLowerCase(),isPublic);
   }
  }
 }
 if(/\.jsonc?(?:$|!)/.test(file)||file.endsWith('status.json')){
  try{
   const inspect=(value,keys=[])=>{
    if(Array.isArray(value)){value.forEach((v,i)=>inspect(v,[...keys,String(i)]));return;}
    if(value&&typeof value==='object'){for(const[k,v]of Object.entries(value))inspect(v,[...keys,k]);return;}
    const key=keys.at(-1)??'';
    if(typeof value==='string'&&/^(?:password|pass|secret|smtp_pass|smtp_password|db_password|access_token|refresh_token)$/i.test(key)&&value.length>=8&&!/REDACTED|test-only|placeholder|REPLACE|REEMPLAZAR|^env\(|^\*+$/i.test(value)){
     // Values are never included in the result, even if synthetic/local.
     add(file,null,'credential_field:'+key.toLowerCase(),isPublic);
    }
   };inspect(JSON.parse(file.endsWith('.jsonc')?stripComments(text):text));
  }catch{/* JSONL and JSONC are scanned line by line above. */}
 }
}
function stripComments(text){
 let result='',quoted=false,escaped=false,line=false,block=false;
 for(let i=0;i<text.length;i++){
  const c=text[i],next=text[i+1];
  if(line){if(c==='\n'){line=false;result+='\n';}continue;}
  if(block){if(c==='*'&&next==='/'){block=false;i++;}continue;}
  if(quoted){result+=c;if(escaped)escaped=false;else if(c==='\\')escaped=true;else if(c==='"')quoted=false;continue;}
  if(c==='"'){quoted=true;result+=c;}else if(c==='/'&&next==='/'){line=true;i++;}else if(c==='/'&&next==='*'){block=true;i++;}else result+=c;
 }
 return result.replace(/,\s*([}\]])/g,'$1');
}
function scanZip(b,file){
 // Read central directory in memory; never extract paths from the archive.
 let eocd=-1;for(let i=b.length-22;i>=Math.max(0,b.length-65557);i--){if(b.readUInt32LE(i)===0x06054b50){eocd=i;break;}}
 if(eocd<0){skipped.push({file,reason:'unsupported ZIP directory'});return;}
 const count=b.readUInt16LE(eocd+10);let offset=b.readUInt32LE(eocd+16),total=0;
 for(let i=0;i<count;i++){
  if(b.readUInt32LE(offset)!==0x02014b50)throw Error('Invalid ZIP directory');
  const flags=b.readUInt16LE(offset+8),method=b.readUInt16LE(offset+10),size=b.readUInt32LE(offset+20),expanded=b.readUInt32LE(offset+24),names=b.readUInt16LE(offset+28),extra=b.readUInt16LE(offset+30),comment=b.readUInt16LE(offset+32),local=b.readUInt32LE(offset+42);
  const name=b.subarray(offset+46,offset+46+names).toString();offset+=46+names+extra+comment;
  if(name.endsWith('/'))continue;
  if((flags&1)||expanded>32*1024*1024||total+expanded>128*1024*1024||![0,8].includes(method)){skipped.push({file:file+'!/'+name,reason:'archive limits/encryption/format'});continue;}
  const start=local+30+b.readUInt16LE(local+26)+b.readUInt16LE(local+28);
  const raw=b.subarray(start,start+size);const data=method===8?inflateRawSync(raw,{maxOutputLength:32*1024*1024}):raw;total+=data.length;
  scan(decode(data),file+'!/'+name,publicSet.has(file));
 }
 archivesScanned++;
}
const excludedWalk=new Set(['.dart_tool','build','node_modules','.gradle','.kotlin','.idea','ephemeral','Pods','.symlinks','.publication-work','clusters','.git']);
const sourceFiles=[],gitMetadata=[];
async function walk(dir=''){
 for(const entry of await fs.readdir(path.join(root,dir),{withFileTypes:true})){
  const file=path.posix.join(dir,entry.name);
  if(entry.name==='.git'){gitMetadata.push(file);continue;}
  if(entry.isSymbolicLink()){skipped.push({file,reason:'symbolic link'});continue;}
  if(entry.isDirectory()){if(!excludedWalk.has(entry.name))await walk(file);continue;}
  sourceFiles.push(file);
  const stat=await fs.stat(path.join(root,file));if(stat.size>32*1024*1024){skipped.push({file,reason:'file exceeds 32 MiB scan limit'});continue;}
  if(file.endsWith('.zip')){scanZip(await fs.readFile(path.join(root,file)),file);continue;}
  if(textExtensions.has(path.extname(file))||path.basename(file).startsWith('.env')||path.basename(file)==='.gitignore')scan(decode(await fs.readFile(path.join(root,file))),file,publicSet.has(file));
 }
}
await walk();
const secretsInCandidates=findings.filter(f=>f.publishCandidate);
let firstRepositoryConfirmed=false;
try{firstRepositoryConfirmed=JSON.parse(await fs.readFile(path.join(outputDir,'HISTORY_REVIEW.json'),'utf8')).ownerConfirmedFirstRepository===true;}catch{/* No attestation supplied. */}
const required=['pubspec.yaml','pubspec.lock','lib/main.dart','.env.example','test/supabase_auth_test.dart','supabase/migrations/20261213000500_rls_and_read_models.sql','supabase/audit/run.mjs'];
const requiredMissing=required.filter(p=>!publicSet.has(p));
const forbiddenCandidates=candidates.filter(p=>/(?:^|\/)(?:private|node_modules|clusters|\.temp|\.dart_tool|build)(?:\/|$)/.test(p)||/\.(?:apk|aab|zip|jks|keystore)$/.test(p));
const result={scope:root,gitHistory:{available:gitMetadata.includes('.git'),ownerConfirmedFirstRepository:firstRepositoryConfirmed,nestedGitMetadata:gitMetadata,reason:gitMetadata.includes('.git')?'Present; history review must be performed separately':firstRepositoryConfirmed?'Not applicable: no existing Git history and owner confirmed this is the first repository.':'No Git repository/history in the supplied project. Historical exposure cannot be certified.'},filesScanned,archivesScanned,publishCandidates:candidates.length,secretFindings:findings,publicIdentifiers,syntheticFixtures,secretFindingsInCandidates:secretsInCandidates.length,requiredMissing,forbiddenCandidates,skipped,limitations:['Pattern-based scan is not a guarantee of absence of unknown secret formats.','Builds, caches, database clusters and dependencies are excluded from text scanning and publication.','Images/screenshots are not OCR-scanned; provenance and personal data need human review.','No remote GitHub repository or Cloud credential validity was queried.']};
await fs.mkdir(outputDir,{recursive:true});
await fs.writeFile(path.join(outputDir,'AUDIT_RESULTS.json'),JSON.stringify(result,null,2));
await fs.writeFile(path.join(root,'.publication-work/publish-candidates.json'),JSON.stringify(candidates,null,2));
console.log(JSON.stringify({filesScanned,archivesScanned,publishCandidates:candidates.length,totalSecretCandidates:findings.length,secretFindingsInCandidates:secretsInCandidates.length,requiredMissing,forbiddenCandidates,findings:findings.map(({secretValue,...f})=>f),gitHistoryAvailable:result.gitHistory.available}));
if(secretsInCandidates.length||requiredMissing.length||forbiddenCandidates.length)process.exitCode=1;
