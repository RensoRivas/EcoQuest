import fs from 'node:fs/promises';
import path from 'node:path';
import {context,check,adminCreate,here,redact} from './local.mjs';
const stage=process.argv[2];const c=await context();
try{
  if(stage==='before'){
    const user=await adminCreate(c,'preexisting',{full_name:'\t\n ',role:'admin',balance:1000000});
    await fs.writeFile(path.join(here,'private/preexisting.json'),JSON.stringify(user));
    const dest=path.join(c.workdir,'supabase/migrations');await fs.mkdir(dest,{recursive:true});
    const names=(await fs.readdir('supabase/migrations')).filter(n=>n.endsWith('.sql')).sort();
    for(const name of names.slice(0,5))await fs.copyFile(path.join('supabase/migrations',name),path.join(dest,name),1);
    console.log('Real preexisting Auth user created; first five migrations staged.');
  }else if(stage==='buckets'){
    const spec=JSON.parse(await fs.readFile('supabase/storage/buckets.json','utf8'));
    const results=[];
    for(const b of spec.buckets){
      const response=await c.http('/storage/v1/bucket',{method:'POST',key:c.service,token:c.service,body:{id:b.id,name:b.id,public:false,file_size_limit:b.fileSizeLimit,allowed_mime_types:b.allowedMimeTypes}});
      check(response);results.push({id:b.id,status:response.status,private:true,sizeLimit:b.fileSizeLimit});
    }
    const dest=path.join(c.workdir,'supabase/migrations');
    for(const name of (await fs.readdir('supabase/migrations')).filter(n=>n.includes('00600')||n.includes('00700')))await fs.copyFile(path.join('supabase/migrations',name),path.join(dest,name),1);
    await fs.writeFile(path.join(here,'evidence/bucket-creation.json'),JSON.stringify(results,null,2));
    console.log('All three buckets created through real Storage API; migrations 006/007 staged.');
  }else throw new Error('Expected before or buckets');
}catch(e){console.error(redact(e.message));process.exitCode=1;}finally{await c.owner.end();}
