import {readFileSync,writeFileSync} from 'node:fs';
const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_'))throw Error('Invalid isolated credentials');
const endpoint=url+'/rest/v1/futgal_checkpoints';
const headers={apikey:key,'Content-Type':'application/json'};
const file='checkpoint-actas.json';
const mode=process.argv[2];
if(mode==='restore'){
 const r=await fetch(endpoint+'?id=eq.2026-2027-liga&select=payload',{headers,signal:AbortSignal.timeout(60000)});
 if(!r.ok)throw Error('Checkpoint restore failed HTTP '+r.status);
 const rows=await r.json();
 if(rows.length>1)throw Error('Unexpected checkpoint count');
 writeFileSync(file,JSON.stringify(rows[0]?.payload??{}),{mode:0o600});
 console.log('Private checkpoint restored');
}else if(mode==='save'){
 const payload=JSON.parse(readFileSync(file,'utf8'));
 if(!payload||Array.isArray(payload)||typeof payload!=='object'||Buffer.byteLength(JSON.stringify(payload))>20000000)throw Error('Invalid checkpoint');
 const r=await fetch(endpoint,{method:'POST',headers:{...headers,Prefer:'resolution=merge-duplicates'},body:JSON.stringify({id:'2026-2027-liga',payload,updated_at:new Date().toISOString()}),signal:AbortSignal.timeout(60000)});
 if(!r.ok)throw Error('Checkpoint save failed HTTP '+r.status);
 console.log('Private checkpoint saved');
}else throw Error('Expected restore or save');
