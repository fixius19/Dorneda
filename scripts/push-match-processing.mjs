import {detectMatchEvents} from './push-match-events.mjs';
import {detectCallupEvents} from './push-callup-events.mjs';
export const categoriesForScope=scope=>{if(scope==='official')return ['fixture','fixture_change','result'];if(scope==='local')return ['upcoming','callup'];if(scope==='all')return ['fixture','fixture_change','result','upcoming','callup'];throw Error('Invalid event scope')};
export async function processMatch({current,previous,persist,now=new Date(),scope='all'}){
 if(typeof persist!=='function'||!Number.isFinite(now.getTime()))throw Error('Invalid processor configuration');
 const categories=categoriesForScope(scope);
 const baseline=previous?.officialObserved===false?null:previous;
 const callup=detectCallupEvents(previous?.localObserved===false?null:previous,current,now);
 const events=[...detectMatchEvents(baseline,current,now),...callup.events].filter(e=>categories.includes(e.category));
 const next={...current,publishedPlayers:callup.publishedPlayers,officialObserved:scope!=='local'||previous?.officialObserved===true,localObserved:scope!=='official'||previous?.localObserved===true};
 if(scope==='local'&&previous){for(const key of ['kickoff','source_time','status','venue','home_score','away_score'])next[key]=previous[key]}
 if(scope==='official'){next.publishedPlayers=previous?.publishedPlayers||[];next.closed=previous?.closed??false;next.players=previous?.players||[]}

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
