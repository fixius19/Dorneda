import {allowedPushEndpoint} from './push-endpoint-policy.mjs';
// Inject a reviewed, pinned Web Push library. No credentials in source.
// web-push sendNotification uses Node HTTPS without following redirects.
export function createPushTransport({library,subject,publicKey,privateKey}){
 if(typeof library?.sendNotification!=='function'||!subject||!publicKey||!privateKey)throw Error('Push transport not configured');
 return async (recipient,payload)=>{
  if(!allowedPushEndpoint(recipient.endpoint)||! /^[A-Za-z0-9_-]{87}$/.test(recipient.p256dh||'')||! /^[A-Za-z0-9_-]{22}$/.test(recipient.auth||''))throw Error('Invalid subscription');
  try{
   const r=await library.sendNotification({endpoint:recipient.endpoint,keys:{p256dh:recipient.p256dh,auth:recipient.auth}},JSON.stringify({title:payload.title,body:payload.body}),{vapidDetails:{subject,publicKey,privateKey},TTL:3600,urgency:'normal',timeout:10000});
   return r.statusCode;
  }catch(e){if(Number.isInteger(e?.statusCode))return e.statusCode;throw Error('Push transport failed')}
 };
}
