import fs from 'node:fs/promises';
import path from 'node:path';
import pg from 'pg';
import crypto from 'node:crypto';
import {fileURLToPath} from 'node:url';
export const here=path.dirname(fileURLToPath(import.meta.url));
export const root=path.resolve(here,'../../..');
export const sleep=ms=>new Promise(r=>setTimeout(r,ms));
export async function readText(file){const b=await fs.readFile(file);return (b[0]===255&&b[1]===254?b.toString('utf16le'):b.toString('utf8')).replace(/^\uFEFF/,'');}
export async function readJson(file){return JSON.parse(await readText(file));}
export function localUrl(value){const u=new URL(value);if(!['127.0.0.1','localhost','[::1]'].includes(u.hostname))throw new Error('Refusing a non-loopback service');return u;}
export function redact(value){
  if(Array.isArray(value))return value.map(redact);
  if(value&&typeof value==='object')return Object.fromEntries(Object.entries(value).map(([k,v])=>[k,/password|secret|access_token|refresh_token|token_hash|confirmation_url/i.test(k)?'[REDACTED]':redact(v)]));
  if(typeof value==='string')return value.replace(/eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+/g,'[REDACTED_JWT]').replace(/sb_(secret|publishable)_[A-Za-z0-9_-]+/g,'[REDACTED_KEY]').replace(/postgres(?:ql)?:\/\/\S+/g,'[REDACTED_DB_URL]').replace(/([?&#](?:token|access_token|refresh_token|apikey)=)[^&#\s]+/gi,'$1[REDACTED]');
  return value;
}
export async function context(){
  const state=await readJson(path.join(here,'current-stack.json'));
  const raw=await readText(path.join(here,'private/status.json'));
  let status;try{status=JSON.parse(raw);}catch{status=JSON.parse(raw.slice(raw.indexOf('{'),raw.lastIndexOf('}')+1));}
  const data=status.data??status;
  const api=data.API_URL??data.api?.url;
  const dbUrl=data.DB_URL??data.db?.url;
  const anon=data.ANON_KEY??data.auth?.anon_key??data.PUBLISHABLE_KEY??data.auth?.publishable_key;
  const service=data.SERVICE_ROLE_KEY??data.auth?.service_role_key;
  if(!api||!dbUrl||!anon||!service){
    const keys=[];function walk(o,p=''){for(const[k,v]of Object.entries(o)){if(v&&typeof v==='object')walk(v,p+k+'.');else keys.push(p+k);}}walk(status);
    throw new Error('Unsupported status key paths: '+keys.join(', '));
  }
  localUrl(api);localUrl(dbUrl);
  const cfg=await readJson(path.join(state.workdir,'supabase/config.jsonc'));
  const mail=data.INBUCKET_URL??data.MAILPIT_URL??data.mailpit?.url??`http://127.0.0.1:${cfg.local_smtp.port}`;
  localUrl(mail);
  const owner=new pg.Client({connectionString:dbUrl});await owner.connect();
  const ctx={...state,api,anon,service,owner,mail,
    async connect(){const c=new pg.Client({connectionString:dbUrl});await c.connect();return c;}};
  ctx.http=async(endpoint,{method='GET',token,key=anon,body,headers={},bytes=false,redirect='follow',signal}={})=>{
    const url=new URL(endpoint,api);localUrl(url);
    const requestHeaders={apikey:key,...headers};if(token)requestHeaders.Authorization=`Bearer ${token}`;
    if(body!==undefined&&!bytes){requestHeaders['Content-Type']??='application/json';body=JSON.stringify(body);}
    const res=await fetch(url,{method,headers:requestHeaders,body,redirect,signal});
    const buffer=Buffer.from(await res.arrayBuffer());
    let data;try{data=JSON.parse(buffer.toString());}catch{data=buffer.toString();}
    return {status:res.status,headers:res.headers,data,buffer,endpoint:url.pathname};
  };
  return ctx;
}
export function check(response,allowed=[200,201]){if(!allowed.includes(response.status))throw new Error(JSON.stringify(redact({status:response.status,path:response.endpoint,body:response.data})));return response.data;}
export async function adminCreate(ctx,label,metadata={}){
  const password=crypto.randomBytes(24).toString('base64url')+'aA1!';
  const email=`${label}.${ctx.runId}.${crypto.randomUUID().slice(0,8)}@ecoquest-audit.test`;
  const response=await ctx.http('/auth/v1/admin/users',{method:'POST',key:ctx.service,token:ctx.service,body:{email,password,email_confirm:true,user_metadata:metadata}});
  const data=check(response);return {id:data.id??data.user?.id,email,password};
}
