// Inspect index blobs, not only the working tree. Never commits or pushes.
import fs from 'node:fs/promises';
import crypto from 'node:crypto';
import {spawnSync} from 'node:child_process';
import assert from 'node:assert/strict';
function git(args,{allowFailure=false,binary=false}={}){const r=spawnSync('git',args,{encoding:binary?undefined:'utf8',maxBuffer:64*1024*1024});if(r.status!==0&&!allowFailure)throw Error('Git read failed: '+args[0]);return r;}
const entries=git(['ls-files','--stage','-z']).stdout.split('\0').filter(Boolean).map(line=>{const [meta,file]=line.split('\t');const [mode,blob,stage]=meta.split(' ');assert.equal(stage,'0');return {file,mode,blob};});
const names=new Set(entries.map(e=>e.file));
assert.equal(git(['symbolic-ref','--short','HEAD']).stdout.trim(),'main');
assert.equal(git(['config','--get','remote.origin.url']).stdout.trim(),'https://github.com/RensoRivas/EcoQuest.git');
assert.notEqual(git(['rev-parse','--verify','HEAD'],{allowFailure:true}).status,0,'No commit should have been created');
assert.ok(!names.has('LICENSE'));assert.ok(names.has('assets/images/login_banner.png'));
const forbidden=entries.filter(e=>/(^|\/)(private|original_migrations|node_modules|clusters|build|\.dart_tool|\.temp|\.branches|\.publication-work)(\/|$)/.test(e.file)||/\.(apk|aab|ipa|zip|tar|gz|7z|jks|keystore|p12|pfx|pem|key|p8)$/.test(e.file)||(/(^|\/)\.env(?:\.|$)/.test(e.file)&&!e.file.endsWith('.env.example'))||/qa_reports\/.*\.(png|jpe?g|xml|jsonl)$/.test(e.file));
assert.deepEqual(forbidden,[]);
const batch=spawnSync('git',['cat-file','--batch'],{input:Buffer.from(entries.map(e=>e.blob).join('\n')+'\n'),maxBuffer:64*1024*1024});
assert.equal(batch.status,0);
let offset=0;const blobs=new Map();
for(const entry of entries){const end=batch.stdout.indexOf(10,offset);const header=batch.stdout.subarray(offset,end).toString().split(' ');const size=Number(header[2]);assert.ok(Number.isInteger(size));const bytes=batch.stdout.subarray(end+1,end+1+size);blobs.set(entry.blob,bytes);offset=end+1+size+1;}
const privacy=[];let totalBytes=0;
for(const e of entries){const b=blobs.get(e.blob);totalBytes+=b.length;if(b.includes(0))continue;const text=b.toString('utf8');if(/(?:[A-Za-z]:[\\/](?:Users|Documents and Settings)[\\/]|\/Users\/|\/home\/)[^\s"'<>]+/.test(text))privacy.push({file:e.file,kind:'personal_user_path'});if(/[A-Za-z0-9._%+-]+@(gmail|hotmail|outlook|yahoo|live)\.[A-Za-z.]+/i.test(text))privacy.push({file:e.file,kind:'personal_email'});}
assert.deepEqual(privacy,[]);
const migrationManifest=JSON.parse(await fs.readFile('supabase/deploy/migration-manifest.json','utf8'));
const bannerEntry=entries.find(e=>e.file==='assets/images/login_banner.png');
const banner=blobs.get(bannerEntry.blob);
const provenanceEntry=entries.find(e=>e.file==='assets/images/login_banner.provenance.json');
assert.ok(provenanceEntry);
const provenance=JSON.parse(blobs.get(provenanceEntry.blob).toString('utf8'));
assert.equal(banner.readUInt32BE(16),272);assert.equal(banner.readUInt32BE(20),110);
assert.equal(crypto.createHash('sha256').update(banner).digest('hex'),provenance.sha256);
assert.notEqual(provenance.sha256,'bfb8050bb2bfd66c72c2a3b9a851388de1775e4992c2679a6e11c069df0784b9');
for(const m of migrationManifest){const e=entries.find(x=>x.file==='supabase/migrations/'+m.name);assert.ok(e,m.name);assert.equal(crypto.createHash('sha256').update(blobs.get(e.blob)).digest('hex'),m.sha256,m.name);}
const initial=JSON.parse(await fs.readFile('.publication-work/clone-state.json','utf8'));
const appFiles=entries.filter(e=>/^(lib|test|integration_test)\//.test(e.file)||['pubspec.yaml','pubspec.lock','android/app/src/main/AndroidManifest.xml','android/app/build.gradle.kts'].includes(e.file));
for(const e of appFiles)assert.ok(blobs.get(e.blob).equals(await fs.readFile(initial.clone+'/'+e.file)),e.file+' changed versus validated implementation');
const result={branch:'main',origin:'https://github.com/RensoRivas/EcoQuest.git',commitsCreated:0,pushExecuted:false,stagedFiles:entries.length,stagedBytes:totalBytes,canonicalMigrations:7,appAndTestFilesIdenticalToValidatedSource:appFiles.length,forbiddenFiles:forbidden,personalUserPathsOrEmails:privacy,projectLicenseFile:false,heldMedia:[],originalBanner:{dimensions:[272,110],sha256:provenance.sha256,restrictedPredecessorExcluded:true},publicationReady:true,scope:'Precommit index review; release execution results are recorded separately in RELEASE_VERIFICATION.md'};
await fs.writeFile('docs/publication/STAGED_REVIEW.json',JSON.stringify(result,null,2));
const finalNames=[...new Set([...names,'docs/publication/STAGED_REVIEW.json','docs/publication/STAGED_FILES.txt'])].sort();
await fs.writeFile('docs/publication/STAGED_FILES.txt',finalNames.join('\n')+'\n');
console.log(JSON.stringify(result));
