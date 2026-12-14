// SOLO archivos locales. No conecta a Supabase ni ejecuta SQL.
import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
import {fileURLToPath} from 'node:url';
const here=path.dirname(fileURLToPath(import.meta.url));
const root=path.resolve(here,'../..');
const phase=process.argv[2];
assert.ok(['1-5','6','7'].includes(phase),'Fase requerida: 1-5, 6 o 7');
const baseline=JSON.parse(await fs.readFile(path.join(root,'supabase/audit/integration/evidence/migrations-before.json'),'utf8'));
const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
const destination=path.join(here,'cloud/supabase/migrations');
await fs.mkdir(destination,{recursive:true});
const limit=phase==='1-5'?5:Number(phase);
for(const file of await fs.readdir(destination))assert.ok(baseline.slice(0,limit).some(x=>x.name===file),'Archivo inesperado o fase posterior: '+file);
for(let i=0;i<baseline.length;i++){
  const entry=baseline[i],bytes=await fs.readFile(path.join(root,'supabase/migrations',entry.name));
  assert.equal(hash(bytes),entry.sha256,'Migración canónica alterada: '+entry.name);
  if(i>=limit)continue;
  const out=path.join(destination,entry.name);
  try {await fs.writeFile(out,bytes,{flag:'wx'});} catch(e){if(e.code!=='EEXIST')throw e;assert.equal(hash(await fs.readFile(out)),entry.sha256);}
}
await fs.writeFile(path.join(here,'migration-manifest.json'),JSON.stringify(baseline,null,2));
console.log(`Solo preparación local: ${limit} migraciones disponibles; 7 hashes verificados. Ninguna ejecución remota.`);
