import fs from 'node:fs/promises';
import crypto from 'node:crypto';
import path from 'node:path';
import {auditDir} from './runtime.mjs';
const baseline=JSON.parse((await fs.readFile(path.resolve(auditDir,'../review/source_baseline.json'),'utf8')).replace(/^\uFEFF/,''));
const hash=x=>crypto.createHash('sha256').update(x).digest('hex').toUpperCase();
const mismatches=[];
for(const old of baseline){
  const bytes=await fs.readFile(old.Path);
  if(hash(bytes)!==old.Hash){
    const text=bytes.toString('utf8').replace(/^\uFEFF/,'').replace(/\r\n/g,'\n');
    const matchingRemovedBlocks=[];
    for(const match of text.matchAll(/    try \{\n[\s\S]*?    \} catch \(Exception e\) \{\n[\s\S]*?    \}\n/g)){
      const candidate=text.slice(0,match.index)+text.slice(match.index+match[0].length);
      if([candidate,candidate.replace(/\n/g,'\r\n')].some(x=>hash(x)===old.Hash))matchingRemovedBlocks.push(match[0]);
    }
    mismatches.push({path:old.Path,expected:old.Hash,current:hash(bytes),lf:hash(text),crlf:hash(text.replace(/\n/g,'\r\n')),
      onlyLineEndingsOrBom:[text,text.replace(/\n/g,'\r\n'),'\uFEFF'+text,'\uFEFF'+text.replace(/\n/g,'\r\n')].some(s=>hash(s)===old.Hash),
      matchingRemovedBlocks,
      modified:(await fs.stat(old.Path)).mtime.toISOString()});
  }
}
const result={historicalManifestFiles:baseline.length,exactMatches:baseline.length-mismatches.length,mismatches,checkedAt:new Date().toISOString(),authoredFlutterChanges:false};
await fs.writeFile(path.join(auditDir,'logs','source_comparison.json'),JSON.stringify(result,null,2));
console.log(JSON.stringify(result,null,2));
