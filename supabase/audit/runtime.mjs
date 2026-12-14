import fs from 'node:fs/promises';
import { openSync, closeSync } from 'node:fs';
import path from 'node:path';
import net from 'node:net';
import crypto from 'node:crypto';
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { initdb, postgres, pg_ctl } from '@embedded-postgres/windows-x64';
import pg from 'pg';

export const auditDir = path.dirname(fileURLToPath(import.meta.url));
export const migrationsDir = path.resolve(auditDir, '../migrations');
export const originalsDir = path.join(auditDir, 'original_migrations');
export const delay = ms => new Promise(resolve => setTimeout(resolve, ms));

async function execute(file, args, log) {
  return new Promise((resolve, reject) => {
    const fd = openSync(log, 'a');
    const child = spawn(file, args, { windowsHide: true, stdio: ['ignore', fd, fd] });
    child.once('error', error => { closeSync(fd); reject(error); });
    child.once('exit', code => { closeSync(fd); code === 0 ? resolve() : reject(new Error(`${path.basename(file)} exited ${code}; see ${log}`)); });
  });
}

export async function startDatabase(label) {
  const id = `${label}-${Date.now()}-${crypto.randomUUID().slice(0,8)}`;
  const directory = path.resolve(auditDir, 'clusters', id);
  if (!directory.startsWith(path.resolve(auditDir, 'clusters') + path.sep)) throw new Error('Invalid cluster directory');
  await fs.mkdir(path.dirname(directory), { recursive: true });
  await fs.mkdir(directory); // Never reuse or delete an existing directory.
  const password = crypto.randomBytes(24).toString('hex');
  const passwordFile = path.join(directory, 'local-test-password.txt');
  await fs.writeFile(passwordFile, password, { flag: 'wx' });
  const data = path.join(directory, 'data');
  const log = path.join(directory, 'postgres.log');
  await execute(initdb, ['-D', data, '-U', 'postgres', `--pwfile=${passwordFile}`, '--auth=scram-sha-256', '--encoding=UTF8', '--locale=C', '--no-sync'], log);
  const socket = net.createServer();
  await new Promise((resolve,reject) => { socket.once('error',reject); socket.listen(0,'127.0.0.1',resolve); });
  const port = socket.address().port;
  await new Promise(resolve => socket.close(resolve));
  const fd = openSync(log, 'a');
  const process = spawn(postgres, ['-D', data, '-h', '127.0.0.1', '-p', String(port), '-c', 'max_connections=30'],
    { windowsHide:true, stdio:['ignore',fd,fd] });
  process.once('exit', () => closeSync(fd));
  let startError;
  process.once('error', error => { startError = error; });
  const config = { host:'127.0.0.1', port, user:'postgres', password, database:'postgres', connectionTimeoutMillis:1000 };
  async function connect() { const client = new pg.Client(config); await client.connect(); return client; }
  let ready = false;
  for (let i=0;i<80;i++) {
    if (startError) throw startError;
    try { const c = await connect(); await c.end(); ready=true; break; } catch { await delay(250); }
  }
  if (!ready) throw new Error(`PostgreSQL not ready; see ${log}`);
  const owner = await connect();
  const version = (await owner.query('select version()')).rows[0].version;
  await fs.writeFile(path.join(directory,'environment.json'),JSON.stringify({id,directory,port,host:'127.0.0.1',version,supabaseStack:false},null,2));
  return { id,directory,owner,connect,version,
    async stop() { await owner.end(); await execute(pg_ctl,['-D',data,'-m','fast','-w','stop'],log); }
  };
}

export async function bootstrap(owner) {
  // Compatibility fixtures ONLY. These are not GoTrue, PostgREST or Storage API.
  await owner.query(`
    create role anon nologin;
    create role authenticated nologin;
    create role service_role nologin bypassrls;
    create schema extensions;
    create schema auth;
    create function auth.jwt() returns jsonb language sql stable as $$
      select coalesce(nullif(current_setting('request.jwt.claims',true),''),'{}')::jsonb;
    $$;
    create function auth.uid() returns uuid language sql stable as $$
      select nullif(auth.jwt()->>'sub','')::uuid;
    $$;
    create table auth.users(id uuid primary key,email text unique,raw_user_meta_data jsonb default '{}',created_at timestamptz default now());
    grant usage on schema auth to anon,authenticated,service_role;
    grant execute on function auth.jwt(),auth.uid() to anon,authenticated,service_role;
    create schema storage;
    create table storage.buckets(id text primary key,name text unique,public boolean default false,file_size_limit bigint,allowed_mime_types text[]);
    create table storage.objects(id uuid primary key default gen_random_uuid(),bucket_id text references storage.buckets(id),name text,owner_id text,metadata jsonb,unique(bucket_id,name));
    alter table storage.objects enable row level security;
    grant usage on schema storage to anon,authenticated,service_role;
    grant select,insert,update,delete on storage.objects to anon,authenticated,service_role;
  `);
}

export async function fixtureBuckets(owner) {
  const spec = JSON.parse(await fs.readFile(path.resolve(auditDir,'../storage/buckets.json'),'utf8'));
  for (const b of spec.buckets) await owner.query(
    'insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values($1,$1,$2,$3,$4)',
    [b.id,b.public,b.fileSizeLimit,b.allowedMimeTypes]);
}

export async function migrate(owner, sourceDir=migrationsDir) {
  const files = (await fs.readdir(sourceDir)).filter(x=>x.endsWith('.sql')).sort();
  const results=[];
  for (const file of files) {
    if (file.includes('00600')) await fixtureBuckets(owner);
    try { await owner.query(await fs.readFile(path.join(sourceDir,file),'utf8')); results.push({file,passed:true}); }
    catch (error) { await owner.query('rollback'); error.migration=file; error.completed=results; throw error; }
  }
  return results;
}

export async function asUser(db, uid, action, role='authenticated', anonymous=false) {
  const client=await db.connect();
  try {
    await client.query('begin');
    if (!['authenticated','anon','service_role'].includes(role)) throw new Error('Invalid local role');
    await client.query(`set local role ${role}`);
    await client.query(`select set_config('request.jwt.claims',$1,true)`,[JSON.stringify({sub:uid,role,is_anonymous:anonymous})]);
    const value=await action(client);
    await client.query('commit');
    return value;
  } catch(error) { await client.query('rollback'); throw error; }
  finally { await client.end(); }
}
