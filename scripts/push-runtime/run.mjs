import webPush from 'web-push';
import {runAttendance} from './attendance.mjs';
import {createSupabaseAdapter} from './supabase.mjs';
import {createPushTransport} from '../push-transport.mjs';
try {
 const matchId=process.env.PUSH_MATCH_ID;
 const enabled=process.env.PUSH_MODE==='live'&&process.env.PUSH_LIVE_ENABLED==='true';
 if(process.env.PUSH_MODE==='live'&&!enabled)throw Error('Live disabled');
 const adapter=createSupabaseAdapter({key:process.env.PUSH_SUPABASE_KEY});
 const transport=enabled?createPushTransport({library:webPush,subject:process.env.PUSH_VAPID_SUBJECT,publicKey:process.env.PUSH_VAPID_PUBLIC_KEY,privateKey:process.env.PUSH_VAPID_PRIVATE_KEY}):undefined;
 const ids=process.env.PUSH_AUTO_DISCOVER==='true'?await adapter.upcomingMatches():[matchId];
 console.log(JSON.stringify({mode:enabled?'live':'simulation',fixtures:ids.length}));
 for(const id of ids){
  const result=await runAttendance({matchId:id,...adapter,transport,enabled});
  console.log(JSON.stringify({mode:enabled?'live':'simulation',...result}));
  if(result.failed>0)process.exitCode=1;
 }
} catch {
 console.error('Push execution failed; inspect configuration and database availability.');
 process.exitCode=1;
}
