import {createECDH} from 'node:crypto';
import webPush from 'web-push';
import {createPushTransport} from '../push-transport.mjs';
export async function testDevice({env,fetchImpl=fetch,library=webPush}){
 const {PUSH_DEVICE_ID:id,PUSH_SUPABASE_KEY:key,PUSH_VAPID_PUBLIC_KEY:pub,PUSH_VAPID_PRIVATE_KEY:priv,PUSH_VAPID_SUBJECT:subject,PUSH_CONFIRM:confirm}=env;
 if(confirm!=='SEND_ONE_TEST'||! /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id||'')||!key||!pub||!priv||!subject)throw Error('Invalid configuration');
 const ecdh=createECDH('prime256v1');
 ecdh.setPrivateKey(Buffer.from(priv,'base64url'));
 if(ecdh.getPublicKey().toString('base64url')!==pub)throw Error('VAPID key mismatch');
 const q=new URLSearchParams({id:'eq.'+id,select:'id,endpoint,p256dh,auth',limit:'2'});
 const r=await fetchImpl('https://vychztxbjsuimpoctlxi.supabase.co/rest/v1/push_subscriptions?'+q,{headers:{apikey:key,...(key.startsWith('sb_secret_')?{}:{Authorization:'Bearer '+key})},redirect:'error',signal:AbortSignal.timeout(10000)});
 if(!r.ok)throw Error('Database rejected request');
 const rows=await r.json();
 if(!Array.isArray(rows)||rows.length!==1||rows[0].id!==id)throw Error('Exactly one matching device required');
 const send=createPushTransport({library,subject,publicKey:pub,privateKey:priv});
 const status=await send(rows[0],{title:'Dorneda',body:'Tienes novedades. Abre la aplicación para consultarlas.'});
 if(status<200||status>=300||!Number.isInteger(status))throw Error('Push rejected');
 return {accepted:1,status};
}
if(process.argv[1]&&import.meta.url===new URL('file://'+process.argv[1]).href){
 try{console.log(JSON.stringify(await testDevice({env:process.env})))}catch{console.error('Device test failed; no automatic retry');process.exitCode=1}
}
