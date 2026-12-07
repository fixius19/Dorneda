import webPush from 'web-push';
import {createSupabaseAdapter} from './supabase.mjs';
import {processMatch,categoriesForScope} from '../push-match-processing.mjs';
import {runMatchEvent} from './match-events.mjs';
import {createPushTransport} from '../push-transport.mjs';
try {
 const scope=process.env.PUSH_MATCH_SCOPE;
 if(!['official','local','pending'].includes(scope))throw Error('Invalid runtime scope');
 const categories=categoriesForScope(scope==='pending'?'official':scope);
 const live=process.env.PUSH_MATCH_MODE==='live'&&process.env.PUSH_MATCH_LIVE==='true';
 if(process.env.PUSH_MATCH_MODE==='live'&&!live)throw Error('Live disabled');
 const adapter=createSupabaseAdapter({key:process.env.PUSH_SUPABASE_KEY});
 const transport=live?createPushTransport({library:webPush,subject:process.env.PUSH_VAPID_SUBJECT,publicKey:process.env.PUSH_VAPID_PUBLIC_KEY,privateKey:process.env.PUSH_VAPID_PRIVATE_KEY}):undefined;
 const now=new Date(),matches=scope==='pending'?[]:await adapter.matchEventInputs();
 let detected=0,conflicts=0;
 for(const match of matches){
  if(scope==='local'&&!(Date.parse(match.kickoff)>now.getTime()))continue;
  const state=await adapter.matchEventState(match.id,'official');
  const result=await processMatch({current:{...match,closed:state.closed,players:state.players},previous:state.previous,now,scope,persist:args=>live?adapter.rpc('persist_push_match_events',{...args,p_events:args.p_events.filter(e=>e.category!=='callup')}):Promise.resolve(true)});
  detected+=result.events;
  if(!result.saved)conflicts++;
 }
 console.log(JSON.stringify({mode:live?'live':'simulation',matches:matches.length,detected,conflicts}));
 if(conflicts)throw Error('Concurrent snapshot change');
 for(const event of await adapter.activeMatchEvents()){
  if(!categories.includes(event.category))continue;
  const result=await runMatchEvent({event,...adapter,transport,enabled:live,now:new Date()});
  console.log(JSON.stringify({mode:live?'live':'simulation',...result}));
  if(result.failed>0)process.exitCode=1;
 }
}catch{
 console.error('Match event execution failed; inspect configuration and database availability.');
 process.exitCode=1;
}
