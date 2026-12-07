import {sendPushBatch} from '../push-sender.mjs';
import {simulatePush} from '../push-dry-run.mjs';
const categories=['fixture','fixture_change','upcoming','result','callup'];
export async function runMatchEvent({event,rpc,transport,removeExpired,enabled=false,now=new Date()}){
 if(!event||!/^\d+$/.test(String(event.id))||!categories.includes(event.category)||typeof event.match_id!=='string'||typeof event.revision!=='string'||!(Date.parse(event.expires_at)>now.getTime()))throw Error('Invalid match event');
 const rows=await rpc('push_match_event_candidates',{p_event:String(event.id)});
 if(!Array.isArray(rows)||rows.length>200)throw Error('Invalid recipient batch');
 const recipients=rows.map(r=>({...r,id:r.subscription_id,authorized:true,optIn:true}));
 if(enabled!==true)return simulatePush({category:event.category,recipients});
 return sendPushBatch({enabled:true,eventId:String(event.id),
 loadEvent:async()=>({verified:true,id:String(event.id),matchId:event.match_id,category:event.category,revision:event.revision}),
 loadRecipients:async()=>recipients,
 claim:({subscriptionId})=>rpc('claim_match_event_push',{p_event:String(event.id),p_subscription:subscriptionId}),
 transport,removeExpired});
}
