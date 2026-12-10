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
function validRecovery(id,entry){
 try {
  const u=new URL(id);
  const round=entry?.jornada;
  const age=Date.now()-Date.parse(entry?.fetchedAt);
  return u.protocol==='https:'&&u.hostname==='www.futgal.es'&&Boolean(u.searchParams.get('CodActa')||u.searchParams.get('cod_acta'))&&entry.url===id&&entry.ok===true&&entry.schemaVersion===2&&entry.validacion?.correcto===true&&Number.isInteger(round)&&round>=1&&round<=30&&entry.acta?.jornada===round&&entry.acta.temporada==='2026-2027'&&Boolean(entry.acta.local&&entry.acta.visitante)&&Number.isFinite(age)&&age>=0&&age<7*86400000;
 } catch {return false;}
}
if(mode==='restore'){
 const payload=await readCheckpoint('2026-2027-liga');
 if(recoveryEnabled){
  try {
  const recovery=await readCheckpoint(recoveryId);
  if(!recovery||typeof recovery!=='object'||Array.isArray(recovery))throw Error('Invalid recovery payload');
  for(const [id,entry] of Object.entries(recovery)){
   if(validRecovery(id,entry)&&(!validRecovery(id,payload[id])||Date.parse(entry.fetchedAt)>Date.parse(payload[id].fetchedAt)))Object.defineProperty(payload,id,{value:entry,enumerable:true,writable:true,configurable:true});
  }
  } catch { console.warn('Auxiliary recovery unavailable; using primary checkpoint'); }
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
