import {allowedPushEndpoint,allowedPushRecipient} from './push-endpoint-policy.mjs';
// Inputs must be constructed by trusted server code, never by a public caller.
// No transport, secrets, database writes or identifying output.
export function simulatePush({category,recipients}){
 const result={eligible:0,rejected:0,duplicates:0};
 const seen=new Set();
 for(const r of recipients){
  if(!r||r.authorized!==true||r.optIn!==true||!allowedPushRecipient(r.role,category)||!allowedPushEndpoint(r.endpoint)){result.rejected++;continue}
  if(seen.has(r.endpoint)){result.duplicates++;continue}
  seen.add(r.endpoint);result.eligible++;
 }
 return result;
}
