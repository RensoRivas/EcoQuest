// Privacy review prints paths/categories only, never personal email values.
import fs from 'node:fs/promises';
import {spawnSync} from 'node:child_process';
const g=spawnSync('git',['ls-files','--others','--exclude-standard','-z'],{encoding:'utf8'});
if(g.status!==0)throw Error('Cannot list candidate files');
const cached=spawnSync('git',['ls-files','--cached','-z'],{encoding:'utf8'});
if(cached.status!==0)throw Error('Cannot list staged/tracked files');
const files=[...new Set([...g.stdout.split('\0'),...cached.stdout.split('\0')].filter(Boolean))],findings=[];
for(const file of files){
 if(!/\.(md|txt|json|jsonc|yaml|yml|ps1|mjs|sql|xml)$/.test(file))continue;
 const b=await fs.readFile(file),text=b.toString(b[0]===255?'utf16le':'utf8');
 for(const [index,line]of text.split('\n').entries()){
  if(/(?:[A-Za-z]:[\\/](?:Users|Documents and Settings)[\\/]|\/Users\/|\/home\/)[^\s"'<>]+/.test(line))findings.push({file,line:index+1,category:'machine_user_path'});
  if(/[A-Za-z0-9._%+-]+@(gmail|hotmail|outlook|yahoo|live)\.[A-Za-z.]+/i.test(line))findings.push({file,line:index+1,category:'personal_email_candidate'});
 }
}
await fs.writeFile('.publication-work/metadata-review-private.json',JSON.stringify({files:files.length,findings},null,2));
console.log(JSON.stringify({candidateFiles:files.length,findings}));
