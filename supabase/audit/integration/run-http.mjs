import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import path from 'node:path';
import crypto from 'node:crypto';
import http from 'node:http';
import {context,check,redact,here,root,sleep,readJson,localUrl} from './local.mjs';

const c=await context(),results=[],attempt=crypto.randomUUID().slice(0,8);
const identity={};let sequence=0;
const unique=p=>`${p}-${attempt}-${++sequence}`;
const failStatus=r=>assert.ok(r.status>=400,`Expected rejection at ${r.endpoint}, got ${r.status}`);
async function test(id,name,fn){const start=Date.now();try{const evidence=await fn();results.push({id,name,result:'passed',ms:Date.now()-start,evidence:redact(evidence)});console.log(`PASS ${id} ${name}`);}catch(e){results.push({id,name,result:'failed',ms:Date.now()-start,error:redact(e.message)});console.log(`FAIL ${id} ${redact(e.message)}`);}}
const rest=(user,endpoint,options={})=>c.http('/rest/v1/'+endpoint,{...options,token:user?.token,headers:{'Accept-Profile':'ecoquest','Content-Profile':'ecoquest',...options.headers}});
const rpc=async(user,name,body)=>rest(user,'rpc/'+name,{method:'POST',body});
const scalar=async(sql,args=[])=>Object.values((await c.owner.query(sql,args)).rows[0])[0];
const jpeg=await fs.readFile(path.join(root,'assets/images/rewards/reusable_bag.jpg'));

async function signup(label){
  const email=`${label}.${c.runId}.${attempt}@ecoquest-audit.test`,password=crypto.randomBytes(24).toString('base64url')+'Aa1!';
  const response=await c.http('/auth/v1/signup',{method:'POST',body:{email,password,data:{full_name:`HTTP ${label}`,role:'admin',balance:999999}}});
  const data=check(response);assert.ok(data.user?.id??data.id);assert.ok(!data.access_token,'Confirmation must be required');
  const user={id:data.user?.id??data.id,email,password};
  const rejected=await c.http('/auth/v1/token?grant_type=password',{method:'POST',body:{email,password}});failStatus(rejected);
  let message;
  for(let i=0;i<60;i++){
    const listing=await (await fetch(new URL('/api/v1/messages',c.mail))).json();
    message=listing.messages?.find(m=>m.To?.some(t=>t.Address?.toLowerCase()===email));
    if(message)break;await sleep(300);
  }
  assert.ok(message,'Signup confirmation email must reach local Mailpit');
  const detail=await (await fetch(new URL(`/api/v1/message/${message.ID}`,c.mail))).json();
  const source=(detail.HTML??'')+'\n'+(detail.Text??'');
  const url=source.match(/https?:\/\/[^\s"'<>]+\/auth\/v1\/verify\?[^\s"'<>]+/)?.[0]?.replaceAll('&amp;','&');
  assert.ok(url,'Confirmation URL missing');localUrl(url);
  const verified=await fetch(url,{redirect:'manual'});assert.ok([200,302,303].includes(verified.status));
  const login=check(await c.http('/auth/v1/token?grant_type=password',{method:'POST',body:{email,password}}));
  assert.ok(login.access_token&&login.refresh_token);assert.ok(login.user.email_confirmed_at);
  user.token=login.access_token;user.refresh=login.refresh_token;
  const claims=JSON.parse(Buffer.from(user.token.split('.')[1],'base64url'));assert.equal(claims.sub,user.id);assert.equal(claims.role,'authenticated');
  return user;
}
async function photo(user,bucket='ecoquest-avatars',mime='image/jpeg',bytes=jpeg){
  const asset=check(await rpc(user,'prepare_photo',{p_bucket_id:bucket,p_mime_type:mime}));
  const uploaded=await c.http(`/storage/v1/object/${bucket}/${asset.object_path}`,{method:'POST',token:user.token,body:bytes,bytes:true,headers:{'Content-Type':mime,'x-upsert':'false'}});
  check(uploaded);check(await rpc(user,'finalize_photo',{p_photo_id:asset.id}));return asset;
}
async function slot({past=false,capacity=1}={}){
  const sector=(await c.owner.query('insert into ecoquest.collection_sectors(name) values($1) returning id',[unique('HTTP sector')])).rows[0].id;
  const day=await scalar("select ((now() at time zone 'America/Lima')::date+$1::int)::text",[past?-1:1]);
  if(past)return (await c.owner.query('insert into ecoquest.collection_slots(sector_id,service_date,start_minute,end_minute,capacity) values($1,$2,540,600,$3) returning *',[sector,day,capacity])).rows[0];
  return check(await rpc(identity.admin,'admin_save_slot',{p_id:null,p_sector_id:sector,p_date:day,p_start_minute:540,p_end_minute:600,p_capacity:capacity,p_enabled:true}));
}
function requestBody(s,address=unique('HTTP address'),operation=unique('request')){return {p_operation_id:operation,p_material_code:'plastic',p_slot_id:s.id,p_address:address,p_latitude:-13.52,p_longitude:-71.97};}
async function pastRequest(user){
  const s=await slot({past:true,capacity:100});
  const r=(await c.owner.query(`insert into ecoquest.collection_requests(user_id,material_code,slot_id,operation_id,address,owner_name_snapshot,scheduled_date,sector_name_snapshot,slot_capacity_snapshot,slot_enabled_snapshot)
    select $1,'plastic',s.id,$2,$3,'HTTP historical fixture',s.service_date,z.name,s.capacity,s.enabled from ecoquest.collection_slots s join ecoquest.collection_sectors z on z.id=s.sector_id where s.id=$4 returning *`,[user.id,unique('historical'),unique('Past HTTP address'),s.id])).rows[0];
  check(await rpc(identity.admin,'admin_change_collection_status',{p_request_id:r.id,p_next:'confirmed',p_reason:null}));
  check(await rpc(identity.admin,'admin_change_collection_status',{p_request_id:r.id,p_next:'onTheWay',p_reason:null}));return {r,s};
}
async function credit(user,weight=100){const {r,s}=await pastRequest(user);const a=check(await rpc(identity.admin,'complete_collection',{p_request_id:r.id,p_weight_kg:weight}));return {r,s,a};}
async function reward({cost=1,stock=2}={}){
  const asset=await photo(identity.admin,'ecoquest-rewards');const category=await scalar('select id from ecoquest.reward_categories order by name limit 1');
  return check(await rpc(identity.admin,'admin_save_reward',{p_id:null,p_expected_revision:null,p_name:unique('HTTP reward'),p_description:'Real integration reward',p_category_id:category,p_cost:cost,p_stock:stock,p_photo_id:asset.id,p_active:true,p_demonstrative:true}));
}
const redeem=(user,r,operation=unique('redeem'))=>rpc(user,'redeem_reward',{p_reward_id:r.id,p_expected_cost:Number(r.cost),p_operation_id:operation});
async function race(lock,args,actions){
  const blocker=await c.connect();let jobs,waiting=0;
  try{
    await blocker.query('begin');await blocker.query(lock,args);jobs=actions.map(fn=>fn());
    for(let i=0;i<150;i++){waiting=Number(await scalar("select count(*) from pg_stat_activity where datname=current_database() and wait_event_type='Lock'"));if(waiting>=2)break;await sleep(40);}
    await blocker.query('commit');const responses=await Promise.all(jobs);assert.ok(waiting>=2,'HTTP calls must be blocked concurrently');return {responses,waiting};
  }finally{await blocker.query('rollback');await blocker.end();if(jobs)await Promise.allSettled(jobs);}
}

try{
  await test('INT01.1','Seven migrations recorded on real Supabase PostgreSQL',async()=>{
    const schema=await readJson(path.join(here,'evidence/schema-created.json'));assert.equal(schema.history.length,7);
    assert.equal(schema.tables.find(x=>x.schemaname==='ecoquest').count,31);
    const before=await readJson(path.join(here,'private/preexisting.json'));
    assert.equal(await scalar('select display_name from ecoquest.profiles where id=$1',[before.id]),'Ciudadano');
    return {database:schema.version,migrations:7,domainTables:31,privateTables:3};
  });
  for(const label of ['admin','a','b'])await test(`INT02.${label}`,'Real signup, email confirmation, password login: '+label,async()=>{
    identity[label]=await signup(label);
    const profile=check(await rest(identity[label],`profiles?id=eq.${identity[label].id}&select=id,display_name,status`));assert.equal(profile[0].id,identity[label].id);
    const roles=check(await rest(identity[label],'user_roles?select=role'));assert.equal(roles[0].role,'citizen');
    return {roleBeforePromotion:'citizen',emailConfirmed:true,jwtAcceptedByRest:true};
  });
  if(!identity.admin||!identity.a||!identity.b)throw new Error('Auth prerequisites failed; dependent tests not executed');
  await c.owner.query("update ecoquest.user_roles set role='admin' where user_id=$1",[identity.admin.id]);
  await fs.writeFile(path.join(here,'private',`accounts-${attempt}.json`),JSON.stringify(identity));
  await test('INT02.password','Wrong password rejected and refresh creates a usable session',async()=>{
    failStatus(await c.http('/auth/v1/token?grant_type=password',{method:'POST',body:{email:identity.a.email,password:'Wrong-Audit-Password1!'}}));
    const refreshed=check(await c.http('/auth/v1/token?grant_type=refresh_token',{method:'POST',body:{refresh_token:identity.a.refresh}}));
    identity.a.token=refreshed.access_token;identity.a.refresh=refreshed.refresh_token;
    check(await rest(identity.a,'profiles?select=id'));return {wrongPasswordRejected:true,refreshedJwtAccepted:true};
  });
  await test('INT03.roles','Real JWTs enforce citizen/admin row and column permissions',async()=>{
    const own=check(await rest(identity.a,'profiles?select=id'));assert.equal(own.length,1);assert.equal(own[0].id,identity.a.id);
    assert.ok(check(await rest(identity.admin,'profiles?select=id')).length>=4);
    failStatus(await rest(identity.a,`user_roles?user_id=eq.${identity.a.id}`,{method:'PATCH',body:{role:'admin'}}));
    failStatus(await rest(identity.a,`profiles?id=eq.${identity.a.id}`,{method:'PATCH',body:{status:'active'}}));
    failStatus(await rest(identity.a,'point_entries',{method:'POST',body:{user_id:identity.a.id,kind:'legacy_credit',delta:999999,description:'Forged'}}));
    failStatus(await rest(identity.a,'rewards?id=not.is.null',{method:'PATCH',body:{stock:999999}}));
    failStatus(await rpc(identity.a,'complete_collection',{p_request_id:crypto.randomUUID(),p_weight_kg:100}));
    return {roleEditDenied:true,creditInjectionDenied:true,stockEditDenied:true,adminRpcDenied:true};
  });
  await test('INT03.jwt','Missing and tampered JWTs cannot read domain data',async()=>{
    failStatus(await rest(null,'profiles?select=id'));
    const parts=identity.a.token.split('.');parts[2]=(parts[2][0]==='a'?'b':'a')+parts[2].slice(1);
    failStatus(await rest({...identity.a,token:parts.join('.')},'profiles?select=id'));
  });
  await test('INT03.private','Internal schema is not exposed by PostgREST',async()=>{
    failStatus(await c.http('/rest/v1/role_audit?select=*',{token:identity.admin.token,headers:{'Accept-Profile':'ecoquest_private'}}));
  });
  await test('INT03.guide','Admin guide updates are readable by citizens but citizen edits are forbidden',async()=>{
    const education=check(await rest(identity.admin,'guide_education?select=*'))[0];
    const body={p_expected_revision:Number(education.revision),p_title:unique('HTTP education'),p_description:'Updated through real RPC'};
    check(await rpc(identity.admin,'admin_save_guide_education',body));
    assert.equal(check(await rest(identity.a,'guide_education?select=title'))[0].title,body.p_title);
    failStatus(await rpc(identity.a,'admin_save_guide_education',{...body,p_expected_revision:Number(education.revision)+1}));
    assert.equal(check(await rest(identity.a,'guide_categories?select=material_code')).length,5);
  });
  await test('INT03.request','Collection RPC creates pending, snapshots owner and supports replay',async()=>{
    const s=await slot(),body=requestBody(s);const first=check(await rpc(identity.a,'request_collection',body));const again=check(await rpc(identity.a,'request_collection',body));assert.equal(first.id,again.id);assert.equal(first.user_id,identity.a.id);assert.equal(first.status,'pending');
    failStatus(await rpc(identity.a,'request_collection',{...body,p_address:'Different payload address'}));
    const other=check(await rest(identity.b,`collection_requests?id=eq.${first.id}&select=id`));assert.equal(other.length,0);
  });
  await test('INT03.points','Admin validates historical transit request through HTTP; citizens cannot duplicate credits',async()=>{
    const {r,a}=await credit(identity.a);assert.equal(Number(a.awarded_points),1000);
    const replay=check(await rpc(identity.admin,'complete_collection',{p_request_id:r.id,p_weight_kg:100}));assert.equal(replay.request_id,r.id);
    failStatus(await rpc(identity.admin,'complete_collection',{p_request_id:r.id,p_weight_kg:101}));
    const balance=check(await rest(identity.a,'points_summary?select=available,historical'));assert.equal(Number(balance[0].available),1000);
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where request_id=$1',[r.id])),1);
    await credit(identity.b);
    return {credit:1000,duplicates:0,note:'Past schedule seeded by local SQL to avoid waiting a real day; validation uses real admin HTTP/JWT'};
  });
  await test('INT04.upload','Real JPEG uploads, finalizes and downloads with identical bytes',async()=>{
    identity.avatarA=await photo(identity.a);
    const downloaded=await c.http(`/storage/v1/object/authenticated/${identity.avatarA.bucket_id}/${identity.avatarA.object_path}`,{token:identity.a.token});assert.equal(downloaded.status,200);assert.ok(downloaded.buffer.equals(jpeg));
    return {bytes:jpeg.length,sha256:crypto.createHash('sha256').update(downloaded.buffer).digest('hex')};
  });
  await test('INT04.limits','Storage API rejects oversized binary and disallowed MIME',async()=>{
    const big=check(await rpc(identity.a,'prepare_photo',{p_bucket_id:'ecoquest-avatars',p_mime_type:'image/jpeg'}));
    const oversized=await c.http(`/storage/v1/object/ecoquest-avatars/${big.object_path}`,{method:'POST',token:identity.a.token,body:Buffer.alloc(5242881,0x41),bytes:true,headers:{'Content-Type':'image/jpeg'}});
    failStatus(oversized);assert.match(JSON.stringify(oversized.data),/size|large|exceed|maximum/i);
    const wrong=check(await rpc(identity.a,'prepare_photo',{p_bucket_id:'ecoquest-avatars',p_mime_type:'image/png'}));
    const disallowed=await c.http(`/storage/v1/object/ecoquest-avatars/${wrong.object_path}`,{method:'POST',token:identity.a.token,body:Buffer.from('<svg></svg>'),bytes:true,headers:{'Content-Type':'image/svg+xml'}});
    failStatus(disallowed);assert.match(JSON.stringify(disallowed.data),/mime|type|supported/i);
    return {oversizedStatus:oversized.status,disallowedMimeStatus:disallowed.status};
  });
  await test('INT05.isolation','Private avatar cannot be read, signed, listed or overwritten by another citizen',async()=>{
    identity.avatarB=await photo(identity.b);
    const a=identity.avatarA;
    failStatus(await c.http(`/storage/v1/object/authenticated/${a.bucket_id}/${a.object_path}`,{token:identity.b.token}));
    failStatus(await c.http(`/storage/v1/object/sign/${a.bucket_id}/${a.object_path}`,{method:'POST',token:identity.b.token,body:{expiresIn:10}}));
    const list=check(await c.http('/storage/v1/object/list/ecoquest-avatars',{method:'POST',token:identity.b.token,body:{prefix:identity.a.id,limit:100}}));assert.equal(list.length,0);
    const overwrite=await c.http(`/storage/v1/object/${a.bucket_id}/${a.object_path}`,{method:'POST',token:identity.a.token,body:Buffer.from('overwrite'),bytes:true,headers:{'Content-Type':'image/jpeg','x-upsert':'true'}});failStatus(overwrite);
    const after=await c.http(`/storage/v1/object/authenticated/${a.bucket_id}/${a.object_path}`,{token:identity.a.token});assert.ok(after.buffer.equals(jpeg));
  });
  await test('INT05.sign','Private public URL fails; signed URL downloads then expires',async()=>{
    const a=identity.avatarA;failStatus(await c.http(`/storage/v1/object/public/${a.bucket_id}/${a.object_path}`));
    const result=check(await c.http(`/storage/v1/object/sign/${a.bucket_id}/${a.object_path}`,{method:'POST',token:identity.a.token,body:{expiresIn:2}}));
    const signed=result.signedURL??result.signedUrl;assert.ok(signed);
    const endpoint=signed.startsWith('/storage/v1')?signed:'/storage/v1'+signed;
    const initial=await c.http(endpoint);assert.equal(initial.status,200);assert.ok(initial.buffer.equals(jpeg));
    let expired;for(let i=0;i<15;i++){await sleep(1000);expired=await c.http(endpoint);if(expired.status>=400)break;}
    failStatus(expired);return {signedDownload:true,expiredStatus:expired.status};
  });
  await test('INT05.lifecycle','Referenced photo survives delete; retired orphan can be removed through Storage API',async()=>{
    const a=identity.avatarA;
    check(await rest(identity.a,`profiles?id=eq.${identity.a.id}`,{method:'PATCH',body:{avatar_photo_id:a.id}}),[200,204]);
    failStatus(await rpc(identity.a,'retire_photo',{p_photo_id:a.id}));
    await c.http(`/storage/v1/object/${a.bucket_id}`,{method:'DELETE',token:identity.a.token,body:{prefixes:[a.object_path]}});
    const retained=await c.http(`/storage/v1/object/authenticated/${a.bucket_id}/${a.object_path}`,{token:identity.a.token});assert.equal(retained.status,200);
    check(await rest(identity.a,`profiles?id=eq.${identity.a.id}`,{method:'PATCH',body:{avatar_photo_id:null}}),[200,204]);
    check(await rpc(identity.a,'retire_photo',{p_photo_id:a.id}));
    check(await c.http(`/storage/v1/object/${a.bucket_id}`,{method:'DELETE',token:identity.a.token,body:{prefixes:[a.object_path]}}));
    failStatus(await c.http(`/storage/v1/object/authenticated/${a.bucket_id}/${a.object_path}`,{token:identity.a.token}));
  });
  await test('INT05.catalog','Citizen cannot upload catalog; admin publishes reward photo for citizen readers',async()=>{
    failStatus(await rpc(identity.a,'prepare_photo',{p_bucket_id:'ecoquest-rewards',p_mime_type:'image/jpeg'}));
    const r=await reward();const asset=check(await rest(identity.a,`photo_assets?id=eq.${r.photo_id}&select=*`))[0];assert.ok(asset);
    const file=await c.http(`/storage/v1/object/authenticated/${asset.bucket_id}/${asset.object_path}`,{token:identity.a.token});assert.equal(file.status,200);assert.ok(file.buffer.equals(jpeg));
  });
  await test('INT05.ecopoint','Real ecopoint photo stays private until referenced and is readable after publication',async()=>{
    const asset=await photo(identity.admin,'ecoquest-ecopoints');
    failStatus(await c.http(`/storage/v1/object/authenticated/${asset.bucket_id}/${asset.object_path}`,{token:identity.a.token}));
    const pointBody={p_id:null,p_expected_revision:null,p_name:unique('HTTP ecopoint'),p_address:'Audit collection point',p_latitude:-13.52,p_longitude:-71.97,
      p_opening_hours:'Lunes 09:00-17:00',p_description:'Real API photo test',p_active:true,p_demonstrative:true,
      p_acceptance:[{group_code:'paper_cardboard',rate:6}],p_daily_hours:{'1':'09:00-17:00'},p_recommendations:['Keep dry'],p_photo_id:asset.id};
    const point=check(await rpc(identity.admin,'admin_save_ecopoint',pointBody));
    failStatus(await rpc(identity.a,'admin_save_ecopoint',{...pointBody,p_name:'Citizen cannot create'}));
    const read=check(await rest(identity.a,`ecopoints?id=eq.${point.id}&select=latitude,longitude`))[0];assert.equal(Number(read.latitude),-13.52);assert.equal(Number(read.longitude),-71.97);
    const downloaded=await c.http(`/storage/v1/object/authenticated/${asset.bucket_id}/${asset.object_path}`,{token:identity.a.token});assert.equal(downloaded.status,200);assert.ok(downloaded.buffer.equals(jpeg));
    return {bucket:asset.bucket_id,bytes:downloaded.buffer.length,published:true};
  });
  await test('INT06.capacity','Two simultaneous HTTP requests cannot reserve the last place twice',async()=>{
    const s=await slot();const result=await race('select id from ecoquest.collection_slots where id=$1 for update',[s.id],[
      ()=>rpc(identity.a,'request_collection',requestBody(s)),()=>rpc(identity.b,'request_collection',requestBody(s))]);
    assert.equal(result.responses.filter(r=>r.status===200).length,1);
    assert.equal(Number(await scalar("select count(*) from ecoquest.collection_requests where slot_id=$1 and status<>'cancelled'",[s.id])),1);
    return {concurrentBlocked:result.waiting,statuses:result.responses.map(r=>r.status)};
  });
  await test('INT06.requestReplay','Concurrent identical reservation retries consume a single place',async()=>{
    const s=await slot(),body=requestBody(s);
    const result=await race('select id from ecoquest.collection_slots where id=$1 for update',[s.id],[()=>rpc(identity.a,'request_collection',body),()=>rpc(identity.a,'request_collection',body)]);
    const first=check(result.responses[0]),second=check(result.responses[1]);assert.equal(first.id,second.id);
    assert.equal(Number(await scalar('select count(*) from ecoquest.collection_requests where slot_id=$1',[s.id])),1);
    return {concurrentBlocked:result.waiting,requests:1};
  });
  await test('INT06.credit','Concurrent admin validations produce one activity and one credit by HTTP',async()=>{
    const {r,s}=await pastRequest(identity.a),body={p_request_id:r.id,p_weight_kg:1};
    const result=await race('select id from ecoquest.collection_slots where id=$1 for update',[s.id],[()=>rpc(identity.admin,'complete_collection',body),()=>rpc(identity.admin,'complete_collection',body)]);
    result.responses.forEach(x=>check(x));assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where request_id=$1',[r.id])),1);
    return {concurrentBlocked:result.waiting,credits:1};
  });
  await test('INT06.stock','Two users cannot redeem the same last stock unit by HTTP',async()=>{
    const r=await reward({stock:1});const result=await race('select id from ecoquest.rewards where id=$1 for update',[r.id],[()=>redeem(identity.a,r),()=>redeem(identity.b,r)]);
    assert.equal(result.responses.filter(r=>r.status===200).length,1);assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),0);
    return {concurrentBlocked:result.waiting,statuses:result.responses.map(r=>r.status)};
  });
  await test('INT06.replay','Two concurrent identical HTTP redemptions produce one receipt and debit',async()=>{
    const r=await reward(),op=unique('same-op');const result=await race('select user_id from ecoquest.point_accounts where user_id=$1 for update',[identity.a.id],[()=>redeem(identity.a,r,op),()=>redeem(identity.a,r,op)]);
    const receipts=result.responses.map(x=>check(x));assert.equal(receipts[0].id,receipts[1].id);
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where redemption_id=$1',[receipts[0].id])),1);
    return {concurrentBlocked:result.waiting,receipts:1,debits:1};
  });
  await test('INT06.balance','Concurrent different purchases cannot overdraw one user account',async()=>{
    const exact=await signup('exact');await credit(exact,0.1);const r=await reward({stock:2,cost:1});
    const result=await race('select user_id from ecoquest.point_accounts where user_id=$1 for update',[exact.id],[()=>redeem(exact,r),()=>redeem(exact,r)]);
    assert.equal(result.responses.filter(x=>x.status===200).length,1);const balance=check(await rest(exact,'points_summary?select=available'))[0];assert.equal(Number(balance.available),0);
    return {concurrentBlocked:result.waiting,statuses:result.responses.map(x=>x.status)};
  });
  await test('INT06.lost','Lost HTTP response after commit can be retried without a second debit',async()=>{
    const r=await reward(),op=unique('lost-response');let upstreamStatus;
    const proxy=http.createServer(async(req,res)=>{
      try{const chunks=[];for await(const chunk of req)chunks.push(chunk);const reply=await c.http('/rest/v1/rpc/redeem_reward',{
        method:'POST',token:identity.a.token,body:JSON.parse(Buffer.concat(chunks)),headers:{'Content-Profile':'ecoquest','Accept-Profile':'ecoquest'}});
        upstreamStatus=reply.status;res.destroy();
      }catch{res.destroy();}
    });
    await new Promise(resolve=>proxy.listen(0,'127.0.0.1',resolve));
    try{
      await assert.rejects(()=>fetch(`http://127.0.0.1:${proxy.address().port}/drop`,{method:'POST',body:JSON.stringify({p_reward_id:r.id,p_expected_cost:1,p_operation_id:op})}));
      assert.equal(upstreamStatus,200);const retry=check(await redeem(identity.a,r,op));
      assert.equal(Number(await scalar('select count(*) from ecoquest.reward_redemptions where user_id=$1 and operation_id=$2',[identity.a.id,op])),1);
      assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where redemption_id=$1',[retry.id])),1);
      assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),1);
      return {upstreamCommitted:true,responseDropped:true,receiptsAfterRetry:1,debitsAfterRetry:1};
    }finally{await new Promise(resolve=>proxy.close(resolve));}
  });
  await test('INT03.revocation','Revoked admin loses RPC permission even while its signed JWT remains valid',async()=>{
    await c.owner.query("update ecoquest.user_roles set role='citizen' where user_id=$1",[identity.admin.id]);
    try{const denied=await rpc(identity.admin,'complete_collection',{p_request_id:crypto.randomUUID(),p_weight_kg:1});failStatus(denied);assert.equal(denied.data.code,'42501');}
    finally{await c.owner.query("update ecoquest.user_roles set role='admin' where user_id=$1",[identity.admin.id]);}
  });
  await test('INT02.logout','Real logout revokes the refresh token',async()=>{
    check(await c.http('/auth/v1/logout?scope=local',{method:'POST',token:identity.b.token}),[200,204]);
    failStatus(await c.http('/auth/v1/token?grant_type=refresh_token',{method:'POST',body:{refresh_token:identity.b.refresh}}));
    return {refreshRevoked:true,note:'Already-issued access JWT lifetime is not claimed to be instantly revoked'};
  });
  await test('INT03.final','Live schema catalog and final balance/stock invariants remain valid',async()=>{
    assert.equal(Number(await scalar('select count(*) from (select user_id from ecoquest.point_entries group by user_id having sum(delta)<0) x')),0);
    assert.equal(Number(await scalar('select count(*) from ecoquest.rewards where stock<0')),0);
    const source=await fs.readFile(path.join(root,'supabase/review/post_deploy_checks.sql'),'utf8');const checks=await c.owner.query(source);
    for(const q of checks.slice(5))assert.equal(q.rowCount,0);
  });
}catch(e){console.error('Prerequisite failure:',redact(e.message));results.push({id:'SETUP',name:'Dependent prerequisites',result:'failed',error:redact(e.message)});}
finally{
  const summary={attempt,runId:c.runId,executed:results.length,passed:results.filter(r=>r.result==='passed').length,failed:results.filter(r=>r.result==='failed').length,results};
  await fs.writeFile(path.join(here,'evidence',`http-${Date.now()}.json`),JSON.stringify(summary,null,2));
  await c.owner.end();console.log(JSON.stringify({executed:summary.executed,passed:summary.passed,failed:summary.failed}));if(summary.failed)process.exitCode=1;
}
