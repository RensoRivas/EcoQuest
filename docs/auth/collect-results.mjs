// Recopilación local: no conecta a Supabase ni ejecuta migraciones.
import fs from 'node:fs/promises';
import crypto from 'node:crypto';
import path from 'node:path';
import assert from 'node:assert/strict';
const base='docs/auth/evidence/';
const read=async file=>{const b=await fs.readFile(file);return b.toString(b[0]===255&&b[1]===254?'utf16le':'utf8').replace(/^\uFEFF/,'');};
const events=(await read(base+'flutter-tests-deduplicated-final.jsonl')).split('\n').flatMap(line=>{try{return [JSON.parse(line)];}catch{return [];}});
const done=events.findLast(e=>e.type==='done');assert.equal(done?.success,true);
const tests=events.filter(e=>e.type==='testDone'&&!e.hidden);
const names=new Map(events.filter(e=>e.type==='testStart').map(e=>[e.test.id,e.test]));
const suites=new Map(events.filter(e=>e.type==='suite').map(e=>[e.suite.id,e.suite.path]));
const totals={executed:tests.length,passed:tests.filter(e=>e.result==='success'&&!e.skipped).length,failed:tests.filter(e=>e.result!=='success'&&!e.skipped).length,skipped:tests.filter(e=>e.skipped).length};
assert.equal(totals.failed,0);
const byFile={};for(const t of tests){const test=names.get(t.testID);const file=(test?.root_url??suites.get(test?.suiteID))?.split('/').at(-1)??'unknown';byFile[file]=(byFile[file]??0)+1;}
const analyze=await read(base+'analyze-deduplicated-final.log');assert.match(analyze,/No issues found/);
const build=await read(base+'build-debug-deduplicated-final.log');assert.match(build,/Built.*app-debug\.apk/);
const apk='build/app/outputs/flutter-apk/app-debug.apk';
const digest=bytes=>crypto.createHash('sha256').update(bytes).digest('hex');
const apkBytes=await fs.readFile(apk);
const baseline=JSON.parse(await read('supabase/audit/integration/evidence/source-before.json'));
const changed=[];
for(const f of baseline){if(digest(await fs.readFile(f.file))!==f.sha256)changed.push(f.file);}
const migrationBaseline=JSON.parse(await read('supabase/deploy/migration-manifest.json'));
for(const m of migrationBaseline)assert.equal(digest(await fs.readFile('supabase/migrations/'+m.name)),m.sha256,m.name);
const manifest=await read('build/app/intermediates/merged_manifests/debug/processDebugManifest/AndroidManifest.xml');
assert.match(manifest,/android:scheme="ecoquest"/);assert.match(manifest,/android:host="auth-callback"/);assert.match(manifest,/android.intent.category.BROWSABLE/);assert.match(manifest,/flutter_deeplinking_enabled[\s\S]{0,80}android:value="false"/);
const gradle=baseline.find(x=>x.file.replaceAll('\\','/')==='android/app/build.gradle.kts');assert.ok(gradle);assert.equal(digest(await fs.readFile(gradle.file)),gradle.sha256);
const connectivity=JSON.parse(await read(base+'read-only-cloud-check.json'));
const summary={project:'E:\\EcoQuest\\ecoquest',projectRef:'stbdmqbhjwwzixivehdn',analyze:'passed',tests:totals,testsByFile:byFile,apk:{path:path.resolve(apk),bytes:apkBytes.length,sha256:digest(apkBytes),type:'debug',build:'passed'},manifestCallbackVerified:true,unchangedMigrations:migrationBaseline.length,appGradleUnchanged:true,changedExistingSourceFiles:changed,cloudCheck:connectivity,remoteAuthWritesExecuted:false,realUsersCreated:false,remoteRolesAssigned:false,pendingRealScenarios:[
 'Login, logout and role-specific access using approved real accounts.',
 'Real signup and email confirmation, only after authorization to create accounts.',
 'Existing invitation opened on Android with the newly installed app.',
 'Real password recovery and invalid/expired email links on Android.',
 'Real password change with current password and SMTP reauthentication nonce.',
 'Native encrypted persistence, token refresh and offline/restart behavior on Android.'
]};
await fs.writeFile(base+'RESULTADOS.json',JSON.stringify(summary,null,2));
console.log(JSON.stringify(summary));
