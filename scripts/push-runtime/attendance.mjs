import {sendPushBatch} from '../push-sender.mjs';
import {simulatePush} from '../push-dry-run.mjs';
export async function runAttendance({matchId,rpc,transport,removeExpired,enabled=false,now=new Date(),clock=()=>new Date()}){
 if(typeof matchId!=='string'||!matchId||matchId.length>200)throw Error('Invalid match');
 const rows=await rpc('push_attendance_candidates',{p_match:matchId});
 if(!Array.isArray(rows)||rows.length>200)throw Error('Invalid recipient batch');
 const recipients=rows.map(r=>({...r,authorized:true,optIn:true}));
 if(enabled!==true)return simulatePush({category:'attendance',recipients});
 return sendPushBatch({enabled:true,eventId:matchId,
 loadEvent:async()=>({verified:true,id:matchId,matchId,category:'attendance',revision:now.toISOString().slice(0,10)}),
 loadRecipients:async()=>recipients,
 claim:({subscriptionId,eventKey})=>rpc('claim_attendance_push',{p_subscription:subscriptionId,p_event:eventKey,p_match:matchId}),
 transport,removeExpired,clock});
}
