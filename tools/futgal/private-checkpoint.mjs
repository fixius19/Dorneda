import {readFileSync,writeFileSync} from 'node:fs';
const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_'))throw Error('Invalid isolated credentials');
const endpoint=url+'/rest/v1/futgal_checkpoints';
const headers={apikey:key,'Content-Type':'application/json'};
const file='checkpoint-actas.json';
const mode=process.argv[2];
const recoveryId='2026-2027-liga-recovery';
const recoveryEnabled=process.env.FUTGAL_RECOVERY_ENABLED==='true';
async function readCheckpoint(id){
 const r=await fetch(endpoint+'?id=eq.'+id+'&select=payload',{headers,signal:AbortSignal.timeout(60000)});
 if(!r.ok)throw Error('Checkpoint restore failed HTTP '+r.status);
 const rows=await r.json();
 if(rows.length>1)throw Error('Unexpected checkpoint count');
 return rows[0]?.payload??{};
}
if(mode==='restore'){
 const payload=await readCheckpoint('2026-2027-liga');
 if(recoveryEnabled){
  const recovery=await readCheckpoint(recoveryId);
  for(const [id,entry] of Object.entries(recovery)){
   if(entry?.ok===true&&entry.schemaVersion===2&&entry.validacion?.correcto===true&&Number.isFinite(Date.parse(entry.fetchedAt))&&Date.parse(entry.fetchedAt)<=Date.now()&&(!payload[id]||Date.parse(entry.fetchedAt)>Date.parse(payload[id].fetchedAt)))Object.defineProperty(payload,id,{value:entry,enumerable:true,writable:true,configurable:true});
  }
 }
 writeFileSync(file,JSON.stringify(payload),{mode:0o600});
 console.log('Private checkpoint restored');
}else if(mode==='save'||(mode==='save-recovery'&&recoveryEnabled)){
 const payload=JSON.parse(readFileSync(file,'utf8'));
 if(!payload||Array.isArray(payload)||typeof payload!=='object'||Buffer.byteLength(JSON.stringify(payload))>20000000)throw Error('Invalid checkpoint');
 const r=await fetch(endpoint,{method:'POST',headers:{...headers,Prefer:'resolution=merge-duplicates'},body:JSON.stringify({id:mode==='save-recovery'?recoveryId:'2026-2027-liga',payload,updated_at:new Date().toISOString()}),signal:AbortSignal.timeout(60000)});
 if(!r.ok)throw Error('Checkpoint save failed HTTP '+r.status);
 console.log('Private checkpoint saved');
}else throw Error('Expected restore or save');
