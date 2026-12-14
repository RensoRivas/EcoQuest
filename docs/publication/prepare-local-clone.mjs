// Synthetic LOCAL Git export/clone for reproducibility, never the real history.
import fs from 'node:fs/promises';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
const root=process.cwd(),workspace=path.join(root,'.publication-work');
const files=JSON.parse(await fs.readFile(path.join(workspace,'publish-candidates.json'),'utf8'));
const report=JSON.parse(await fs.readFile('docs/publication/AUDIT_RESULTS.json','utf8'));
if(report.secretFindingsInCandidates||report.requiredMissing.length||report.forbiddenCandidates.length)throw Error('Publication candidates did not pass inspection');
const id=Date.now().toString();
const source=path.join(workspace,'export-'+id),clone=path.join(workspace,'clone-'+id),hooks=path.join(workspace,'empty-hooks');
await fs.mkdir(source);await fs.mkdir(hooks,{recursive:true});
for(const file of files){
 const original=path.resolve(root,file);if(!original.startsWith(root+path.sep))throw Error('Out-of-workspace source');
 const stat=await fs.lstat(original);if(!stat.isFile())throw Error('Only regular files are permitted');
 const target=path.join(source,file);await fs.mkdir(path.dirname(target),{recursive:true});await fs.copyFile(original,target);
}
const options=['-c','core.autocrlf=false','-c','core.hooksPath='+hooks,'-c','commit.gpgsign=false','-c','user.name=EcoQuest local audit','-c','user.email=audit@example.invalid'];
function git(args){const result=spawnSync('git',[...options,...args],{encoding:'utf8'});if(result.status!==0)throw Error('Local export/clone failed: '+result.stderr);}
git(['-C',source,'init','--initial-branch=publication-audit']);
git(['-C',source,'config','core.autocrlf','false']);
git(['-C',source,'add','--all']);
git(['-C',source,'commit','-m','Local publication audit snapshot; not project history']);
git(['clone','--local','--no-hardlinks','--config','core.autocrlf=false',source,clone]);
await fs.copyFile(path.join(clone,'.env.example'),path.join(clone,'.env'));
const state={source,clone,files:files.length,syntheticLocalCommit:true,published:false};
await fs.writeFile(path.join(workspace,'clone-state.json'),JSON.stringify(state,null,2));
console.log(JSON.stringify(state));
