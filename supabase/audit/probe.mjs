import fs from 'node:fs/promises';
import path from 'node:path';
import {startDatabase,bootstrap,migrate,auditDir} from './runtime.mjs';
const db=await startDatabase('compile');
let result={version:db.version,cluster:db.directory,supabaseStack:false};
try {
  await bootstrap(db.owner);
  result.migrations=await migrate(db.owner);
  result.passed=true;
  console.log('All seven migrations executed on isolated PostgreSQL:',db.version);
} catch(error) {
  result={...result,passed:false,migration:error.migration,code:error.code,message:error.message,where:error.where,completed:error.completed};
  console.log(JSON.stringify(result,null,2));
  process.exitCode=1;
} finally {
  await fs.writeFile(path.join(auditDir,'logs',`compile-${Date.now()}.json`),JSON.stringify(result,null,2));
  await db.stop();
}
