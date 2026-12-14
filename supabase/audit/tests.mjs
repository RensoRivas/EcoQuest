import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs/promises';
import path from 'node:path';
import { asUser, delay, migrationsDir } from './runtime.mjs';

export async function runTests(db,options={}) {
  const owner=db.owner, results=[];
  const users={a:crypto.randomUUID(),b:crypto.randomUUID(),admin:crypto.randomUUID(),suspended:crypto.randomUUID(),anonymous:crypto.randomUUID()};
  for(const [name,id] of Object.entries(users)) await owner.query(
    'insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',[id,`${name}@audit.invalid`,{full_name:`Audit ${name}`,role:'admin',balance:999999}]);
  await owner.query("update ecoquest.user_roles set role='admin' where user_id=$1",[users.admin]);
  await owner.query("update ecoquest.profiles set status='suspended' where id=$1",[users.suspended]);
  const category=(await owner.query('select id from ecoquest.reward_categories order by name limit 1')).rows[0].id;
  let serial=0;
  const unique=prefix=>`${prefix}-${++serial}-${crypto.randomUUID().slice(0,8)}`;
  const sql=(uid,text,params=[])=>asUser(db,uid,c=>c.query(text,params));
  const scalar=async(text,params=[])=>Object.values((await owner.query(text,params)).rows[0])[0];
  const fail=async(fn,code)=>{
    await assert.rejects(fn,error=>{if(code)assert.equal(error.code,code,error.message);return true;});
  };
  const test=async(id,name,fn)=>{
    const start=Date.now();
    try {const evidence=await fn();results.push({id,name,result:'passed',ms:Date.now()-start,evidence});console.log(`PASS ${id} ${name}`);}
    catch(error){results.push({id,name,result:'failed',ms:Date.now()-start,error:{message:error.message,code:error.code,where:error.where,stack:error.stack}});console.log(`FAIL ${id} ${error.message}`);}
  };
  async function slot({past=false,capacity=1000,sector=null,start=540,end=600,enabled=true}={}) {
    const sid=sector??(await owner.query('insert into ecoquest.collection_sectors(name) values($1) returning id',[unique('Sector')])).rows[0].id;
    return (await owner.query(`insert into ecoquest.collection_slots(sector_id,service_date,start_minute,end_minute,capacity,enabled)
      values($1,(now() at time zone 'America/Lima')::date+$2::integer,$3,$4,$5,$6) returning *`,[sid,past?-2:2,start,end,capacity,enabled])).rows[0];
  }
  async function request(uid=users.a,s=null,address=unique('Address'),op=unique('request')) {
    s??=await slot();
    return (await sql(uid,'select * from ecoquest.request_collection($1,$2,$3,$4,null,null)',[op,'plastic',s.id,address])).rows[0];
  }
  async function pastRequest(uid=users.a) {
    const s=await slot({past:true});
    const r=(await owner.query(`insert into ecoquest.collection_requests(user_id,material_code,slot_id,operation_id,address,owner_name_snapshot,
      scheduled_date,sector_name_snapshot,slot_capacity_snapshot,slot_enabled_snapshot)
      select $1,'plastic',s.id,$2,$3,'Audit owner',s.service_date,c.name,s.capacity,s.enabled
      from ecoquest.collection_slots s join ecoquest.collection_sectors c on c.id=s.sector_id where s.id=$4 returning *`,
      [uid,unique('past'),unique('Past address'),s.id])).rows[0];
    await sql(users.admin,"select * from ecoquest.admin_change_collection_status($1,'confirmed',null)",[r.id]);
    await sql(users.admin,"select * from ecoquest.admin_change_collection_status($1,'onTheWay',null)",[r.id]);
    return {r,s};
  }
  async function credit(uid=users.a,weight=100) {
    const {r}=await pastRequest(uid);
    const a=(await sql(users.admin,'select * from ecoquest.complete_collection($1,$2)',[r.id,weight])).rows[0];
    return {r,a};
  }
  async function photo(uid,bucket='ecoquest-rewards',mime='image/jpeg') {
    return asUser(db,uid,async c=>{
      const a=(await c.query('select * from ecoquest.prepare_photo($1,$2)',[bucket,mime])).rows[0];
      await c.query('insert into storage.objects(bucket_id,name,owner_id,metadata) values($1,$2,$3,$4)',[bucket,a.object_path,uid,{mimetype:mime,size:1000}]);
      return (await c.query('select * from ecoquest.finalize_photo($1)',[a.id])).rows[0];
    });
  }
  async function reward({stock=5,cost=100,active=true}={}) {
    const p=await photo(users.admin);
    return (await sql(users.admin,'select * from ecoquest.admin_save_reward(null,null,$1,$2,$3,$4,$5,$6,$7,true)',
      [unique('Reward'),'Audit description',category,cost,stock,p.id,active])).rows[0];
  }
  async function redeem(uid,r,op=unique('redeem'),cost=r.cost) {
    return (await sql(uid,'select * from ecoquest.redeem_reward($1,$2,$3)',[r.id,cost,op])).rows[0];
  }
  async function lockedRace(lockText,lockParams,actions) {
    const blocker=await db.connect();
    let jobs, waiting=0;
    try {
      await blocker.query('begin'); await blocker.query(lockText,lockParams);
      jobs=actions.map(a=>a());
      for(let i=0;i<100;i++) {
        waiting=Number(await scalar("select count(*) from pg_stat_activity where datname=current_database() and wait_event_type='Lock'"));
        if(waiting>=actions.length) break;
        await delay(40);
      }
      await blocker.query('commit');
      const settled=await Promise.allSettled(jobs);
      assert.ok(waiting>=actions.length,`Expected ${actions.length} simultaneous blocked connections; observed ${waiting}`);
      return {settled,waiting};
    } finally {await blocker.query('rollback');await blocker.end();if(jobs)await Promise.allSettled(jobs);}
  }

  await test('AUTH01','Auth insert trigger creates citizen and zero account, ignoring forged role/balance',async()=>{
    assert.equal(await scalar('select role from ecoquest.user_roles where user_id=$1',[users.a]),'citizen');
    assert.equal(Number(await scalar('select available from ecoquest.points_summary where user_id=$1',[users.a])),0);
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_accounts where user_id=$1',[users.a])),1);
  });
  await test('AUTH02','Whitespace signup name safely falls back instead of blocking signup',async()=>{
    const id=crypto.randomUUID();
    await owner.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',[id,`${id}@audit.invalid`,{full_name:'\t\n  '}]);
    assert.equal(await scalar('select display_name from ecoquest.profiles where id=$1',[id]),'Ciudadano');
  });
  await test('AUTH03','Role changes are audited and cannot be sourced from metadata',async()=>{
    assert.equal(Number(await scalar("select count(*) from ecoquest_private.role_audit where user_id=$1 and next_role='admin'",[users.admin])),1);
    await owner.query('update auth.users set raw_user_meta_data=$2 where id=$1',[users.a,{role:'admin'}]);
    assert.equal(await scalar('select role from ecoquest.user_roles where user_id=$1',[users.a]),'citizen');
  });
  if(options.preexistingAuthId) await test('AUTH04','Migration backfills an existing Auth row with whitespace metadata safely',async()=>{
    assert.equal(await scalar('select display_name from ecoquest.profiles where id=$1',[options.preexistingAuthId]),'Ciudadano');
    assert.equal(await scalar('select role from ecoquest.user_roles where user_id=$1',[options.preexistingAuthId]),'citizen');
    assert.equal(Number(await scalar('select available from ecoquest.points_summary where user_id=$1',[options.preexistingAuthId])),0);
  });
  await test('AUTH05','Null, non-string and very long signup names produce valid profiles',async()=>{
    for(const name of [null,123,{role:'admin'},'Name '.repeat(100)]){
      const id=crypto.randomUUID();await owner.query('insert into auth.users(id,email,raw_user_meta_data) values($1,$2,$3)',[id,`${id}@audit.invalid`,{full_name:name}]);
      const value=await scalar('select display_name from ecoquest.profiles where id=$1',[id]);
      assert.ok(value.length>0&&value.length<=100);assert.equal(await scalar('select role from ecoquest.user_roles where user_id=$1',[id]),'citizen');
    }
  });
  await test('RLS01','Anonymous SQL role has no domain read or RPC permissions',async()=>{
    await fail(()=>asUser(db,null,c=>c.query('select * from ecoquest.profiles'),'anon'),'42501');
    await fail(()=>asUser(db,null,c=>c.query("select ecoquest.prepare_photo('ecoquest-avatars','image/jpeg')"),'anon'),'42501');
  });
  await test('RLS02','Auth anonymous and suspended accounts cannot operate',async()=>{
    await fail(()=>asUser(db,users.anonymous,c=>c.query("select ecoquest.prepare_photo('ecoquest-avatars','image/jpeg')"),'authenticated',true),'42501');
    await fail(()=>sql(users.suspended,"select ecoquest.prepare_photo('ecoquest-avatars','image/jpeg')"),'42501');
    assert.equal((await sql(users.suspended,'select * from ecoquest.profiles')).rows.length,1);
  });
  await test('RLS03','Citizen sees only own profile and roles; administrator may read all',async()=>{
    assert.deepEqual((await sql(users.a,'select id from ecoquest.profiles')).rows.map(x=>x.id),[users.a]);
    assert.deepEqual((await sql(users.a,'select user_id from ecoquest.user_roles')).rows.map(x=>x.user_id),[users.a]);
    assert.ok((await sql(users.admin,'select id from ecoquest.profiles')).rows.length>=5);
  });
  await test('RLS04','Neither citizen nor app admin may edit roles or account status',async()=>{
    for(const uid of [users.a,users.admin]) {
      await fail(()=>sql(uid,"update ecoquest.user_roles set role='admin' where user_id=$1",[uid]),'42501');
      await fail(()=>sql(uid,"update ecoquest.profiles set status='active' where id=$1",[uid]),'42501');
    }
  });
  await test('RLS05','Profile permits own name only and rejects other-user update',async()=>{
    await sql(users.a,"update ecoquest.profiles set display_name='  Citizen   A  ' where id=$1",[users.a]);
    assert.equal(await scalar('select display_name from ecoquest.profiles where id=$1',[users.a]),'Citizen A');
    assert.equal((await sql(users.a,"update ecoquest.profiles set display_name='Hacked' where id=$1 returning id",[users.b])).rowCount,0);
    await fail(()=>sql(users.a,"update ecoquest.profiles set display_name=E'\\n\\t' where id=$1",[users.a]));
  });
  await test('RLS06','Citizen cannot write stock, ledger, account or validated activities directly',async()=>{
    for(const statement of ["update ecoquest.rewards set stock=999",'delete from ecoquest.point_entries',
      'delete from ecoquest.collection_activities',"insert into ecoquest.point_accounts(user_id) values(gen_random_uuid())"]) {
      await fail(()=>sql(users.a,statement),'42501');
    }
  });
  await test('RLS07','Citizen cannot invoke administrative RPCs even with a forged ID',async()=>{
    await fail(()=>sql(users.a,'select ecoquest.complete_collection($1,100)',[crypto.randomUUID()]),'42501');
    await fail(()=>sql(users.a,"select ecoquest.admin_change_collection_status($1,'confirmed',null)",[crypto.randomUUID()]),'42501');
  });
  await test('RLS08','Revoking admin role rejects the next RPC despite the same client claim',async()=>{
    const id=crypto.randomUUID();await owner.query('insert into auth.users(id,email) values($1,$2)',[id,`${id}@audit.invalid`]);
    await owner.query("update ecoquest.user_roles set role='admin' where user_id=$1",[id]);
    assert.equal((await sql(id,'select ecoquest_private.is_admin() as ok')).rows[0].ok,true);
    await owner.query("update ecoquest.user_roles set role='citizen' where user_id=$1",[id]);
    await fail(()=>sql(id,'select ecoquest.complete_collection($1,1)',[crypto.randomUUID()]),'42501');
  });
  await test('EC01','Ecopoint aggregate commits with at least one accepted group',async()=>{
    const e=(await sql(users.admin,`select * from ecoquest.admin_save_ecopoint(null,null,$1,'Audit address',-13.52,-71.97,'Lunes','Audit description',true,true,$2,'{}','[]',null)`,
      [unique('Point'),JSON.stringify([{group_code:'paper_cardboard',rate:7}])])).rows[0];
    assert.equal(Number(await scalar('select count(*) from ecoquest.ecopoint_acceptance where ecopoint_id=$1',[e.id])),1);
  });
  await test('EC02','Invalid child rolls back ecopoint parent; empty materials rejected',async()=>{
    const name=unique('Invalid point');
      await fail(()=>sql(users.admin,`select ecoquest.admin_save_ecopoint(null,null,$1,'Audit address',-13,-71,'Lunes','Text',true,true,$2,'{}','[]',null)`,[name,JSON.stringify([{group_code:'unknown'}])]),'23503');
    assert.equal(Number(await scalar('select count(*) from ecoquest.ecopoints where name=$1',[name])),0);
    await fail(()=>sql(users.admin,`select ecoquest.admin_save_ecopoint(null,null,$1,'Audit address',-13,-71,'Lunes','Text',true,true,'[]','{}','[]',null)`,[name]));
  });
  await test('EC03','Ecopoint edits use revisions and admin deletion cascades favorites only',async()=>{
    const args=[unique('Editable point'),JSON.stringify([{group_code:'plastic',rate:10}])];
    const e=(await sql(users.admin,`select * from ecoquest.admin_save_ecopoint(null,null,$1,'Audit address',-13,-71,'Lunes','Text',true,true,$2,'{}','[]',null)`,args)).rows[0];
    await sql(users.a,'insert into ecoquest.favorites(user_id,ecopoint_id) values($1,$2) on conflict do nothing',[users.a,e.id]);
    await sql(users.a,'insert into ecoquest.favorites(user_id,ecopoint_id) values($1,$2) on conflict do nothing',[users.a,e.id]);
    await fail(()=>sql(users.b,'insert into ecoquest.favorites(user_id,ecopoint_id) values($1,$2)',[users.a,e.id]),'42501');
    assert.equal(Number(await scalar('select count(*) from ecoquest.favorites where ecopoint_id=$1',[e.id])),1);
    const updateArgs=[e.id,e.revision,'Edited',JSON.stringify([{group_code:'plastic',rate:20}])];
    const query=`select * from ecoquest.admin_save_ecopoint($1,$2,$3,'Audit address',-13,-71,'Lunes','Text',true,true,$4,'{}','[]',null)`;
    await sql(users.admin,query,updateArgs);await fail(()=>sql(users.admin,query,updateArgs));
    assert.equal((await sql(users.a,'delete from ecoquest.ecopoints where id=$1 returning id',[e.id])).rowCount,0);
    assert.equal((await sql(users.admin,'delete from ecoquest.ecopoints where id=$1 returning id',[e.id])).rowCount,1);
    assert.equal(Number(await scalar('select count(*) from ecoquest.favorites where ecopoint_id=$1',[e.id])),0);
  });
  await test('GUIDE01','Category editing is atomic, revision checked, and visible to citizens',async()=>{
    const g=(await owner.query("select * from ecoquest.guide_categories where material_code='plastic'")).rows[0];
    const args=['plastic',g.revision,'Summary QA','Description QA',JSON.stringify([{name:'Bottle',description:'Clean',classification:'PET 1'}]),JSON.stringify(['Warning QA'])];
    await sql(users.admin,'select ecoquest.admin_save_guide_category($1,$2,$3,$4,$5,$6)',args);
    assert.equal((await sql(users.a,"select summary from ecoquest.guide_categories where material_code='plastic'")).rows[0].summary,'Summary QA');
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_guide_category($1,$2,$3,$4,$5,$6)',args));
    await fail(()=>sql(users.a,'select ecoquest.admin_save_guide_category($1,$2,$3,$4,$5,$6)',args),'42501');
  });
  await test('GUIDE02','Education and gamification reject stale/invalid edits without partial writes',async()=>{
    const g=(await owner.query('select * from ecoquest.gamification_settings')).rows[0];
    const steps=[{title:'One',description:'First'},{title:'Two',description:'Second'},{title:'Three',description:'Third'}];
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_gamification($1,$2,$3,$4,$5)',[g.revision,'Changed','Changed',JSON.stringify(steps),JSON.stringify([{name:'Invalid',minimum_points:100}])]));
    assert.equal(await scalar('select motivation from ecoquest.gamification_settings'),g.motivation);
    const ed=(await owner.query('select * from ecoquest.guide_education')).rows[0];
    await sql(users.admin,'select ecoquest.admin_save_guide_education($1,$2,$3)',[ed.revision,'New title','New description']);
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_guide_education($1,$2,$3)',[ed.revision,'Stale','Stale']));
  });
  await test('GUIDE03','Gamification rejects numeric titles rather than coercing invalid JSON types',async()=>{
    const g=(await owner.query('select * from ecoquest.gamification_settings')).rows[0];
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_gamification($1,$2,$3,$4,$5)',[g.revision,'Motivation','Validation',
      JSON.stringify([{title:123,description:'One'},{title:'Two',description:'Two'},{title:'Three',description:'Three'}]),
      JSON.stringify([{name:'Zero',minimum_points:0}])]));
    assert.equal(await scalar('select motivation from ecoquest.gamification_settings'),g.motivation);
  });
  await test('GUIDE04','Valid gamification edits persist; duplicate thresholds and stale revisions roll back',async()=>{
    const g=(await owner.query('select * from ecoquest.gamification_settings')).rows[0];
    const steps=JSON.stringify([1,2,3].map(n=>({title:`Step ${n}`,description:`Description ${n}`})));
    const levels=JSON.stringify([{name:'Zero',minimum_points:0},{name:'Hundred',minimum_points:100}]);
    const query='select * from ecoquest.admin_save_gamification($1,$2,$3,$4,$5)';
    const edited=(await sql(users.admin,query,[g.revision,'Valid motivation','Valid validation',steps,levels])).rows[0];
    await fail(()=>sql(users.admin,query,[g.revision,'Stale','Stale',steps,levels]));
    await fail(()=>sql(users.admin,query,[edited.revision,'Wrong','Wrong',steps,JSON.stringify([{name:'A',minimum_points:0},{name:'B',minimum_points:0}])]),'23505');
    assert.equal(await scalar('select motivation from ecoquest.gamification_settings'),'Valid motivation');
  });
  await test('COL01','Collection registers pending with server owner and snapshots',async()=>{
    const r=await request();assert.equal(r.user_id,users.a);assert.equal(r.status,'pending');assert.match(r.code,/^REC-\d+$/);
    assert.equal(r.slot_capacity_snapshot,1000);assert.equal(r.owner_name_snapshot,'Citizen A');
  });
  await test('COL02','Duplicate address/material/date is rejected; other owner permitted',async()=>{
    const s=await slot(), address=unique('Same address');await request(users.a,s,address);
    await fail(()=>request(users.a,s,`  ${address.toUpperCase().replaceAll(' ','   ')}  `));
    // Exact same canonical address is the required duplicate case.
    await fail(()=>request(users.a,s,address.toUpperCase()),'23505');
    await request(users.b,s,address);
  });
  await test('COL03','Reservation idempotency returns same result and rejects another payload',async()=>{
    const s=await slot(),address=unique('Replay address'),op=unique('operation');
    const a=await request(users.a,s,address,op),b=await request(users.a,s,address,op);assert.equal(a.id,b.id);
    await fail(()=>request(users.a,s,unique('Other address'),op));
  });
  await test('COL04','No reservation in past, disabled or zero-capacity slots; invalid coordinates rejected',async()=>{
    for(const options of [{past:true},{enabled:false},{capacity:0}]) await fail(async()=>request(users.a,await slot(options)));
    const s=await slot();await fail(()=>sql(users.a,'select ecoquest.request_collection($1,$2,$3,$4,$5,$6)',[unique('badcoord'),'plastic',s.id,'Valid address',91,1]));
  });
  await test('COL05','Availability counts other owners without returning private addresses',async()=>{
    const s=await slot({capacity:3});await request(users.b,s,'Private B address');
    const rows=(await sql(users.a,'select * from ecoquest.collection_availability($1,$2,$3)',[s.service_date,s.service_date,s.sector_id])).rows;
    assert.equal(rows[0].reserved,1);assert.equal(rows[0].remaining,2);assert.equal('address' in rows[0],false);
    assert.equal((await sql(users.a,'select * from ecoquest.collection_requests where slot_id=$1',[s.id])).rows.length,0);
  });
  await test('COL06','Transitions, cancellation reason and capacity release are enforced',async()=>{
    const s=await slot({capacity:1}),r=await request(users.a,s);
    await fail(()=>sql(users.admin,"select ecoquest.admin_change_collection_status($1,'onTheWay',null)",[r.id]));
    await fail(()=>sql(users.admin,"select ecoquest.admin_change_collection_status($1,'cancelled','  ')",[r.id]));
    await sql(users.admin,"select ecoquest.admin_change_collection_status($1,'cancelled','Audit cancellation')",[r.id]);
    await request(users.b,s);
    await fail(()=>sql(users.admin,"select ecoquest.admin_change_collection_status($1,'confirmed',null)",[r.id]));
  });
  await test('COL07','Capacity cannot fall below reservations and slot identity is immutable',async()=>{
    const s=await slot({capacity:2});await request(users.a,s);
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_slot($1,$2,$3,$4,$5,0,true)',[s.id,s.sector_id,s.service_date,s.start_minute,s.end_minute]));
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_slot($1,$2,$3,600,660,2,true)',[s.id,s.sector_id,s.service_date]));
  });
  await test('COL08','Overlapping slots rejected while adjacent slots allowed',async()=>{
    const s=await slot();
    await fail(()=>slot({sector:s.sector_id,start:570,end:630}),'23P01');
    await slot({sector:s.sector_id,start:600,end:660});
  });
  await test('COL09','Admin slot creation and update preserve previously reserved snapshots',async()=>{
    const sector=(await owner.query('insert into ecoquest.collection_sectors(name) values($1) returning id',[unique('RPC sector')])).rows[0].id;
    const date=await scalar("select ((now() at time zone 'America/Lima')::date+3)::text");
    const s=(await sql(users.admin,'select * from ecoquest.admin_save_slot(null,$1,$2,540,600,2,true)',[sector,date])).rows[0];
    const r=await request(users.a,s);
    await sql(users.admin,'select ecoquest.admin_save_slot($1,$2,$3,540,600,3,false)',[s.id,sector,date]);
    assert.equal(Number(await scalar('select slot_capacity_snapshot from ecoquest.collection_requests where id=$1',[r.id])),2);
    await fail(()=>request(users.b,s));
  });
  await test('PTS01','Completion commits validation and one matching credit',async()=>{
    const {r,a}=await credit(users.a,2.25);assert.equal(Number(a.awarded_points),23);
    assert.equal(await scalar('select status from ecoquest.collection_requests where id=$1',[r.id]),'completed');
    assert.equal(Number(await scalar('select delta from ecoquest.point_entries where request_id=$1',[r.id])),23);
  });
  await test('PTS02','Completion cannot occur before scheduled start or with invalid weight',async()=>{
    const r=await request();
    await sql(users.admin,"select ecoquest.admin_change_collection_status($1,'confirmed',null)",[r.id]);
    await sql(users.admin,"select ecoquest.admin_change_collection_status($1,'onTheWay',null)",[r.id]);
    for(const w of [0,-1,10001,'NaN','Infinity']) await fail(()=>sql(users.admin,'select ecoquest.complete_collection($1,$2)',[r.id,w]));
    await fail(()=>sql(users.admin,'select ecoquest.complete_collection($1,1)',[r.id]));
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where request_id=$1',[r.id])),0);
  });
  await test('PTS03','Completion retry keeps one credit and rejects another weight',async()=>{
    const {r}=await credit(users.a,3);await sql(users.admin,'select ecoquest.complete_collection($1,3)',[r.id]);
    await fail(()=>sql(users.admin,'select ecoquest.complete_collection($1,4)',[r.id]));
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where request_id=$1',[r.id])),1);
  });
  await test('PTS04','Zero tariff still records one completed validated activity',async()=>{
    await sql(users.admin,"update ecoquest.collection_materials set points_per_kg=0 where material_code='plastic'");
    try{const {a}=await credit(users.a,1);assert.equal(Number(a.awarded_points),0);}
    finally{await sql(users.admin,"update ecoquest.collection_materials set points_per_kg=10 where material_code='plastic'");}
  });
  await test('PTS05','Tariff edits cannot alter previous credit or applied rate',async()=>{
    const {r,a}=await credit(users.a,4);
    await sql(users.admin,"update ecoquest.collection_materials set points_per_kg=12 where material_code='plastic'");
    try{assert.equal(Number(await scalar('select applied_rate from ecoquest.collection_activities where request_id=$1',[r.id])),Number(a.applied_rate));}
    finally{await sql(users.admin,"update ecoquest.collection_materials set points_per_kg=10 where material_code='plastic'");}
  });
  await test('PTS06','Deferred constraints reject completion without its activity/credit',async()=>{
    const {r}=await pastRequest(users.b);
    await fail(()=>owner.query("update ecoquest.collection_requests set status='completed' where id=$1",[r.id]));
    assert.equal(await scalar('select status from ecoquest.collection_requests where id=$1',[r.id]),'onTheWay');
  });
  await test('PTS07','Append-only ledger and activities cannot be edited even by owner',async()=>{
    const {r}=await credit(users.b,1);
    await fail(()=>owner.query('update ecoquest.collection_activities set weight_kg=2 where request_id=$1',[r.id]));
    await fail(()=>owner.query('delete from ecoquest.point_entries where request_id=$1',[r.id]));
  });
  await test('PTS08','Injected credit write error rolls back status, validation and credit',async()=>{
    const {r}=await pastRequest(users.a);
    await owner.query(`alter table ecoquest.point_entries add constraint audit_reject_credit check (request_id is distinct from '${r.id}'::uuid)`);
    try{
      await fail(()=>sql(users.admin,'select ecoquest.complete_collection($1,1)',[r.id]),'23514');
      assert.equal(await scalar('select status from ecoquest.collection_requests where id=$1',[r.id]),'onTheWay');
      assert.equal(Number(await scalar('select count(*) from ecoquest.collection_activities where request_id=$1',[r.id])),0);
    }finally{await owner.query('alter table ecoquest.point_entries drop constraint audit_reject_credit');}
  });

  // Prepare spendable accounts from real completion RPC, never from a client balance.
  await credit(users.a,100);await credit(users.b,100);
  await test('REW01','Redemption debits balance and stock together while accumulated points remain',async()=>{
    const r=await reward(),before=(await sql(users.a,'select * from ecoquest.points_summary')).rows[0];
    const receipt=await redeem(users.a,r),after=(await sql(users.a,'select * from ecoquest.points_summary')).rows[0];
    assert.equal(Number(after.available),Number(before.available)-100);assert.equal(after.historical,before.historical);
    assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),4);
    assert.equal(Number(await scalar('select delta from ecoquest.point_entries where redemption_id=$1',[receipt.id])),-100);
  });
  await test('REW02','Insufficient balance, exhausted/inactive reward and changed price leave no receipt',async()=>{
    const poor=crypto.randomUUID();await owner.query('insert into auth.users(id,email) values($1,$2)',[poor,`${poor}@audit.invalid`]);
    const r=await reward();await fail(()=>redeem(poor,r));
    await fail(async()=>redeem(users.a,await reward({stock:0})));
    await fail(async()=>redeem(users.a,await reward({active:false})));
    await fail(()=>redeem(users.a,r,unique('price'),101));
    assert.equal(Number(await scalar('select count(*) from ecoquest.reward_redemptions where user_id=$1',[poor])),0);
  });
  await test('REW03','Redemption retry returns same receipt; another payload is rejected',async()=>{
    const r=await reward(),op=unique('replay'),receipt=await redeem(users.a,r,op);
    assert.equal((await redeem(users.a,r,op)).id,receipt.id);
    await fail(()=>redeem(users.a,r,op,101));
    assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),4);
  });
  await test('REW04','Stale reward editor cannot restore stock sold after opening',async()=>{
    const r=await reward();await redeem(users.a,r);
    await fail(()=>sql(users.admin,'select ecoquest.admin_save_reward($1,$2,$3,$4,$5,$6,$7,$8,true,true)',
      [r.id,r.revision,r.name,r.description,r.category_id,r.cost,r.stock,r.photo_id]));
    assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),4);
  });
  await test('REW05','Delivery is idempotent and does not debit points again',async()=>{
    const r=await reward(),d=await redeem(users.a,r),balance=await scalar('select available from ecoquest.points_summary where user_id=$1',[users.a]);
    const first=(await sql(users.admin,'select * from ecoquest.admin_confirm_reward_delivery($1)',[d.id])).rows[0];
    const second=(await sql(users.admin,'select * from ecoquest.admin_confirm_reward_delivery($1)',[d.id])).rows[0];
    assert.equal(first.delivered_at.toISOString(),second.delivered_at.toISOString());
    assert.equal(await scalar('select available from ecoquest.points_summary where user_id=$1',[users.a]),balance);
  });
  await test('REW06','Injected debit failure restores reward stock, receipt and balance atomically',async()=>{
    const r=await reward({cost:1}),before=await scalar('select available from ecoquest.points_summary where user_id=$1',[users.a]);
    await owner.query(`alter table ecoquest.point_entries add constraint audit_reject_debit check (description <> '${r.name}')`);
    try{
      await fail(()=>redeem(users.a,r),'23514');
      assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),r.stock);
      assert.equal(Number(await scalar('select count(*) from ecoquest.reward_redemptions where reward_id=$1',[r.id])),0);
      assert.equal(await scalar('select available from ecoquest.points_summary where user_id=$1',[users.a]),before);
    }finally{await owner.query('alter table ecoquest.point_entries drop constraint audit_reject_debit');}
  });
  await test('HIST01','Views preserve owner isolation and include noncredited pending/cancelled history',async()=>{
    for(const view of ['points_summary','points_movement_history','activity_history','collection_request_details']){
      const rows=(await sql(users.a,`select * from ecoquest.${view}`)).rows;
      assert.ok(rows.every(r=>r.user_id===users.a));
    }
    const pending=(await sql(users.a,"select * from ecoquest.activity_history where status='pending'")).rows;
    assert.ok(pending.length>0);assert.ok(pending.every(x=>Number(x.points)===0));
  });

  await test('CON01','Concurrent last-slot reservations: exactly one wins',async()=>{
    const s=await slot({capacity:1});const race=await lockedRace('select id from ecoquest.collection_slots where id=$1 for update',[s.id],
      [()=>request(users.a,s),()=>request(users.b,s)]);
    assert.equal(race.settled.filter(x=>x.status==='fulfilled').length,1);
    assert.equal(Number(await scalar("select count(*) from ecoquest.collection_requests where slot_id=$1 and status<>'cancelled'",[s.id])),1);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON02','Concurrent reservation replay consumes one place and returns one ID',async()=>{
    const s=await slot({capacity:1}),address=unique('Concurrent replay'),op=unique('operation');
    const race=await lockedRace('select id from ecoquest.collection_slots where id=$1 for update',[s.id],
      [()=>request(users.a,s,address,op),()=>request(users.a,s,address,op)]);
    assert.ok(race.settled.every(x=>x.status==='fulfilled'));assert.equal(race.settled[0].value.id,race.settled[1].value.id);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON03','Concurrent duplicate validation credits exactly once',async()=>{
    const {r,s}=await pastRequest(users.a);
    const race=await lockedRace('select id from ecoquest.collection_slots where id=$1 for update',[s.id],
      [()=>sql(users.admin,'select * from ecoquest.complete_collection($1,1)',[r.id]),()=>sql(users.admin,'select * from ecoquest.complete_collection($1,1)',[r.id])]);
    assert.ok(race.settled.every(x=>x.status==='fulfilled'));
    assert.equal(Number(await scalar('select count(*) from ecoquest.point_entries where request_id=$1',[r.id])),1);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON04','Concurrent same-account redemptions cannot spend balance twice',async()=>{
    const id=crypto.randomUUID();await owner.query('insert into auth.users(id,email) values($1,$2)',[id,`${id}@audit.invalid`]);
    await credit(id,10);const r=await reward({stock:2,cost:100});
    const race=await lockedRace('select user_id from ecoquest.point_accounts where user_id=$1 for update',[id],
      [()=>redeem(id,r),()=>redeem(id,r)]);
    assert.equal(race.settled.filter(x=>x.status==='fulfilled').length,1);
    assert.equal(Number(await scalar('select available from ecoquest.points_summary where user_id=$1',[id])),0);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON05','Concurrent different users cannot redeem the same last stock unit',async()=>{
    const r=await reward({stock:1,cost:1});
    const race=await lockedRace('select id from ecoquest.rewards where id=$1 for update',[r.id],[()=>redeem(users.a,r),()=>redeem(users.b,r)]);
    assert.equal(race.settled.filter(x=>x.status==='fulfilled').length,1);
    assert.equal(Number(await scalar('select stock from ecoquest.rewards where id=$1',[r.id])),0);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON06','Concurrent redemption replay returns one receipt and one debit',async()=>{
    const r=await reward({cost:1}),op=unique('concurrent-redeem');
    const race=await lockedRace('select user_id from ecoquest.point_accounts where user_id=$1 for update',[users.a],[()=>redeem(users.a,r,op),()=>redeem(users.a,r,op)]);
    assert.ok(race.settled.every(x=>x.status==='fulfilled'));assert.equal(race.settled[0].value.id,race.settled[1].value.id);
    assert.equal(Number(await scalar('select count(*) from ecoquest.reward_redemptions where user_id=$1 and operation_id=$2',[users.a,op])),1);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON07','Two concurrent overlapping slot insertions cannot both commit',async()=>{
    const sector=(await owner.query('insert into ecoquest.collection_sectors(name) values($1) returning id',[unique('Concurrent sector')])).rows[0].id;
    const date=await scalar("select ((now() at time zone 'America/Lima')::date+4)::text");
    const race=await lockedRace('lock table ecoquest.collection_slots in share mode',[],[
      ()=>sql(users.admin,'select ecoquest.admin_save_slot(null,$1,$2,540,600,2,true)',[sector,date]),
      ()=>sql(users.admin,'select ecoquest.admin_save_slot(null,$1,$2,570,630,2,true)',[sector,date])]);
    assert.equal(race.settled.filter(x=>x.status==='fulfilled').length,1);
    return {simultaneouslyBlocked:race.waiting};
  });
  await test('CON08','Concurrent photo attachment and retirement cannot create a dangling reference',async()=>{
    const p=await photo(users.b,'ecoquest-avatars');
    const race=await lockedRace('select id from ecoquest.photo_assets where id=$1 for update',[p.id],[
      ()=>sql(users.b,'update ecoquest.profiles set avatar_photo_id=$1 where id=$2',[p.id,users.b]),
      ()=>sql(users.b,'select ecoquest.retire_photo($1)',[p.id])]);
    assert.equal(race.settled.filter(x=>x.status==='fulfilled').length,1);
    const state=await scalar('select state from ecoquest.photo_assets where id=$1',[p.id]);
    const attached=await scalar('select avatar_photo_id from ecoquest.profiles where id=$1',[users.b]);
    assert.ok((attached===p.id&&state==='ready')||(attached!==p.id&&state==='retired'));
    return {simultaneouslyBlocked:race.waiting};
  });

  await test('STO01','Buckets have the exact private configuration (metadata fixture)',async()=>{
    const rows=(await owner.query('select * from storage.buckets')).rows;assert.equal(rows.length,3);
    for(const b of rows){assert.equal(b.public,false);assert.equal(Number(b.file_size_limit),5242880);assert.deepEqual(b.allowed_mime_types,['image/jpeg','image/png','image/webp']);}
    return {scope:'SQL metadata only; Storage API size/type enforcement not tested'};
  });
  await test('STO02','Citizen uploads only reserved own avatar; admin bucket and unreserved path denied',async()=>{
    await fail(()=>sql(users.a,"select ecoquest.prepare_photo('ecoquest-rewards','image/jpeg')"),'42501');
    await fail(()=>sql(users.a,"insert into storage.objects(bucket_id,name,metadata) values('ecoquest-avatars','forged/path.jpg','{}')"),'42501');
    const p=await photo(users.a,'ecoquest-avatars');assert.equal(p.state,'ready');
  });
  await test('STO03','Avatar and draft reads stay private while published catalog photos are readable',async()=>{
    const p=await photo(users.b,'ecoquest-avatars');
    assert.equal((await sql(users.a,'select * from storage.objects where bucket_id=$1 and name=$2',[p.bucket_id,p.object_path])).rowCount,0);
    assert.equal((await sql(users.admin,'select * from storage.objects where bucket_id=$1 and name=$2',[p.bucket_id,p.object_path])).rowCount,1);
    const draft=await photo(users.admin);assert.equal((await sql(users.a,'select * from storage.objects where name=$1',[draft.object_path])).rowCount,0);
    const r=await reward();assert.equal((await sql(users.a,'select * from ecoquest.photo_assets where id=$1',[r.photo_id])).rowCount,1);
  });
  await test('STO04','Wrong/missing file metadata cannot finalize and wrong owner cannot attach avatar',async()=>{
    const p=(await sql(users.a,"select * from ecoquest.prepare_photo('ecoquest-avatars','image/jpeg')")).rows[0];
    await fail(()=>sql(users.a,'select ecoquest.finalize_photo($1)',[p.id]));
    await sql(users.a,'insert into storage.objects(bucket_id,name,metadata) values($1,$2,$3)',[p.bucket_id,p.object_path,{mimetype:'image/png',size:100}]);
    await fail(()=>sql(users.a,'select ecoquest.finalize_photo($1)',[p.id]));
    const other=await photo(users.b,'ecoquest-avatars');await fail(()=>sql(users.a,'update ecoquest.profiles set avatar_photo_id=$1 where id=$2',[other.id,users.a]));
  });
  await test('STO05','No overwrite or deletion of referenced photo; orphan retirement allows deletion',async()=>{
    const p=await photo(users.a,'ecoquest-avatars');
    await sql(users.a,'update ecoquest.profiles set avatar_photo_id=$1 where id=$2',[p.id,users.a]);
    await fail(()=>sql(users.a,'select ecoquest.retire_photo($1)',[p.id]));
    assert.equal((await sql(users.a,'delete from storage.objects where name=$1 returning id',[p.object_path])).rowCount,0);
    assert.equal((await sql(users.a,"update storage.objects set metadata='{}' where name=$1 returning id",[p.object_path])).rowCount,0);
    await sql(users.a,'update ecoquest.profiles set avatar_photo_id=null where id=$1',[users.a]);
    await sql(users.a,'select ecoquest.retire_photo($1)',[p.id]);
    assert.equal((await sql(users.a,'delete from storage.objects where name=$1 returning id',[p.object_path])).rowCount,1);
  });
  await test('STO06','Receipt snapshot retains photo even when catalog picture changes',async()=>{
    const r=await reward({cost:1});await redeem(users.a,r);const p=await photo(users.admin);
    const current=(await owner.query('select * from ecoquest.rewards where id=$1',[r.id])).rows[0];
    await sql(users.admin,'select ecoquest.admin_save_reward($1,$2,$3,$4,$5,$6,$7,$8,false,true)',[r.id,current.revision,r.name,r.description,r.category_id,r.cost,current.stock,p.id]);
    await fail(()=>sql(users.admin,'select ecoquest.retire_photo($1)',[r.photo_id]));
    assert.equal((await sql(users.a,'select * from ecoquest.photo_assets where id=$1',[r.photo_id])).rowCount,1);
  });
  await test('STO07','Storage preflight rejects prior broad policies and public bucket configuration',async()=>{
    const source=await fs.readFile(path.join(migrationsDir,'20261213000600_storage.sql'),'utf8');
    const preflight=source.match(/do \$preflight\$[\s\S]*?\$preflight\$;/)[0];
    await fail(()=>owner.query(preflight)); // Already-installed policies must force review.
    await owner.query('begin');
    try{
      for(const p of ['ecoquest_photo_upload','ecoquest_photo_read','ecoquest_retired_photo_delete'])await owner.query(`drop policy ${p} on storage.objects`);
      await owner.query("update storage.buckets set public=true where id='ecoquest-avatars'");
      await fail(()=>owner.query(preflight));
    }finally{await owner.query('rollback');}
  });
  await test('DB01','Every domain/private table has RLS and every view uses invoker semantics',async()=>{
    assert.equal(Number(await scalar("select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname in ('ecoquest','ecoquest_private') and c.relkind='r' and not c.relrowsecurity")),0);
    assert.equal(Number(await scalar("select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='ecoquest' and c.relkind='v' and not('security_invoker=true'=any(c.reloptions))")),0);
    await fail(()=>sql(users.a,'select * from ecoquest_private.legacy_id_map'),'42501');
    const functions=(await owner.query("select p.proconfig,p.prosecdef,has_function_privilege('anon',p.oid,'EXECUTE') as anon_execute from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname in ('ecoquest','ecoquest_private')")).rows;
    assert.ok(functions.every(p=>!p.anon_execute));
    assert.ok(functions.filter(p=>p.prosecdef).every(p=>p.proconfig?.includes('search_path=""')));
  });
  await test('MIG01','Reviewed legacy completed activity and receipt preserve unknown actors without duplicates',async()=>{
    const s=await slot({past:true}),rid=crypto.randomUUID(),did=crypto.randomUUID();
    const beforeStock=await scalar('select sum(stock) from ecoquest.rewards');
    await owner.query('begin');
    try{
      await owner.query(`insert into ecoquest.collection_requests(id,user_id,material_code,slot_id,operation_id,address,status,owner_name_snapshot,scheduled_date,sector_name_snapshot,slot_capacity_snapshot,slot_enabled_snapshot)
        select $1,$2,'plastic',s.id,$3,'Legacy address','completed','Legacy owner',s.service_date,'Legacy sector',s.capacity,s.enabled from ecoquest.collection_slots s where s.id=$4`,[rid,users.b,unique('legacy'),s.id]);
      await owner.query('insert into ecoquest.collection_activities(request_id,weight_kg,applied_rate,legacy) values($1,5,10,true)',[rid]);
      await owner.query("insert into ecoquest.point_entries(user_id,kind,delta,request_id,description) values($1,'collection_credit',50,$2,'Reviewed legacy collection')",[users.b,rid]);
      await owner.query(`insert into ecoquest.reward_redemptions(id,user_id,points_spent,title_snapshot,owner_name_snapshot,legacy,delivered_at)
        values($1,$2,25,'Legacy reward','Legacy owner',true,now())`,[did,users.b]);
      await owner.query("insert into ecoquest.point_entries(user_id,kind,delta,redemption_id,description) values($1,'redemption_debit',-25,$2,'Legacy debit')",[users.b,did]);
      await owner.query('commit');
    }catch(e){await owner.query('rollback');throw e;}
    assert.equal(await scalar('select validated_by from ecoquest.collection_activities where request_id=$1',[rid]),null);
    assert.equal(await scalar('select sum(stock) from ecoquest.rewards'),beforeStock);
    await fail(()=>owner.query("insert into ecoquest.point_entries(user_id,kind,delta,request_id,description) values($1,'collection_credit',50,$2,'Duplicate')",[users.b,rid]),'23505');
  });
  await test('MIG02','Stable source mapping prevents remapping the same local ID in a later batch',async()=>{
    const source=crypto.randomUUID(),remote=crypto.randomUUID();
    const first=(await owner.query('insert into ecoquest_private.import_batches(source_id,source_fingerprint,reviewed_by) values($1,$2,$3) returning id',[source,'a'.repeat(64),'Local QA'])).rows[0].id;
    const second=(await owner.query('insert into ecoquest_private.import_batches(source_id,source_fingerprint,reviewed_by) values($1,$2,$3) returning id',[source,'b'.repeat(64),'Local QA'])).rows[0].id;
    await owner.query("insert into ecoquest_private.legacy_id_map(source_id,batch_id,entity,local_id,remote_id) values($1,$2,'request','REC-000001',$3)",[source,first,remote]);
    await fail(()=>owner.query("insert into ecoquest_private.legacy_id_map(source_id,batch_id,entity,local_id,remote_id) values($1,$2,'request','REC-000001',$3)",[source,second,crypto.randomUUID()]),'23505');
  });
  await test('TIME01','Business timezone conversion is Lima, independent of server timezone',async()=>{
    const value=await scalar("select ecoquest_private.slot_starts('2030-01-02'::date,450)");
    assert.equal(value.toISOString(),'2030-01-02T12:30:00.000Z');
  });
  await test('DB02','Final ledger, stock, source references and capacities satisfy all invariants',async()=>{
    assert.equal(Number(await scalar('select count(*) from (select user_id from ecoquest.point_entries group by user_id having sum(delta)<0) s')),0);
    assert.equal(Number(await scalar('select count(*) from ecoquest.rewards where stock<0')),0);
    assert.equal(Number(await scalar("select count(*) from (select s.id from ecoquest.collection_slots s join ecoquest.collection_requests r on r.slot_id=s.id and r.status<>'cancelled' group by s.id having count(*)>s.capacity) x")),0);
    assert.equal(Number(await scalar("select count(*) from ecoquest.collection_requests r left join ecoquest.point_entries e on e.request_id=r.id where r.status='completed' and e.id is null")),0);
  });
  await test('DB03','Read-only post-deploy queries execute and all eight invariant queries are empty',async()=>{
    const source=await fs.readFile(path.resolve(migrationsDir,'../review/post_deploy_checks.sql'),'utf8');
    const queries=await owner.query(source);
    assert.equal(queries.length,13);
    for(const query of queries.slice(5))assert.equal(query.rowCount,0);
    const catalog=(await owner.query(`select
      (select count(*) from pg_tables where schemaname in ('ecoquest','ecoquest_private')) as tables,
      (select count(*) from pg_indexes where schemaname in ('ecoquest','ecoquest_private')) as indexes,
      (select count(*) from pg_constraint c join pg_namespace n on n.oid=c.connamespace where n.nspname in ('ecoquest','ecoquest_private')) as constraints,
      (select count(*) from pg_policies where schemaname in ('ecoquest','ecoquest_private','storage')) as policies`)).rows[0];
    return {catalog,readOnlyQueries:13,zeroRowInvariantQueries:8};
  });
  return {results,users};
}
