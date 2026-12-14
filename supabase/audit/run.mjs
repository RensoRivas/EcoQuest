import fs from 'node:fs/promises';
import path from 'node:path';
import {startDatabase,bootstrap,migrate,auditDir,originalsDir} from './runtime.mjs';
import {runTests} from './tests.mjs';

const original=process.argv.includes('--original');
const db=await startDatabase(original?'baseline':'final');
const output={version:db.version,cluster:db.directory,supabaseStack:false,authAndStorage:'SQL compatibility fixtures, NOT live services',originalMigrations:original};
try {
  await bootstrap(db.owner);
  if(!original) {
    const {randomUUID}=await import('node:crypto');
    output.preexistingAuthId=randomUUID();
    await db.owner.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',
      [output.preexistingAuthId,`${output.preexistingAuthId}@audit.invalid`,{full_name:'\t\n  ',role:'admin'}]);
  }
  output.migrations=await migrate(db.owner,original?originalsDir:undefined);
  Object.assign(output,await runTests(db,{preexistingAuthId:output.preexistingAuthId}));
  output.summary={executed:output.results.length,passed:output.results.filter(t=>t.result==='passed').length,failed:output.results.filter(t=>t.result==='failed').length};
  console.log(JSON.stringify(output.summary));
  if(output.summary.failed)process.exitCode=1;
}catch(error){output.fatal={message:error.message,code:error.code,where:error.where,stack:error.stack,migration:error.migration};console.log(JSON.stringify(output.fatal));process.exitCode=1;}
finally{
  const file=path.join(auditDir,'logs',`${original?'baseline':'final'}-${Date.now()}.json`);
  await fs.writeFile(file,JSON.stringify(output,null,2));console.log('Evidence:',file);
  await db.stop();
}
