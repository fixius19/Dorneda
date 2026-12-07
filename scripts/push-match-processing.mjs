import {detectMatchEvents} from './push-match-events.mjs';
import {detectCallupEvents} from './push-callup-events.mjs';
export async function processMatch({current,previous,persist,now=new Date()}){
 if(typeof persist!=='function'||!Number.isFinite(now.getTime()))throw Error('Invalid processor configuration');
 const callup=detectCallupEvents(previous,current,now);
 const events=[...detectMatchEvents(previous,current,now),...callup.events];
 const next={...current,publishedPlayers:callup.publishedPlayers};
 const batch=events.map(e=>{
  const kickoff=Date.parse(current.kickoff);
  const expiry=e.category==='result'?now.getTime()+24*3600000:Math.min(kickoff,now.getTime()+48*3600000);
  if(!Number.isFinite(expiry)||expiry<=now.getTime())throw Error('Invalid event expiry');
  return {category:e.category,revision:e.revision,expires_at:new Date(expiry).toISOString()};
 });
 const saved=await persist({p_match:current.id,p_previous:previous??null,p_next:next,p_events:batch});
 if(saved!==true&&saved!==false)throw Error('Invalid persistence response');
 return {saved,events:saved?batch.length:0};
}
