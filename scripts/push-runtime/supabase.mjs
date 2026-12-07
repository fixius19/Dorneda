const origin='https://vychztxbjsuimpoctlxi.supabase.co';
export function createSupabaseAdapter({key,fetchImpl=fetch}){
 if(typeof key!=='string'||!key)throw Error('Missing server credential');
 const headers={apikey:key,'Content-Type':'application/json',...(key.startsWith('sb_secret_')?{}:{Authorization:'Bearer '+key})};
 async function request(path,options){
  let response;
  try{response=await fetchImpl(origin+'/rest/v1/'+path,{...options,headers,redirect:'error',signal:AbortSignal.timeout(10000)})}catch{throw Error('Database request failed')}
  if(!response.ok)throw Error('Database request rejected');
  if(response.status===204)return null;
  try{return await response.json()}catch{throw Error('Invalid database response')}
 }
 return {
 async matchEventInputs(){
  const q=new URLSearchParams({select:'id,kickoff,source_time,status,venue,home_score,away_score',or:'(home_team_id.eq.3990553,away_team_id.eq.3990553)',order:'id.asc',limit:'501'});
  const matches=await request('matches?'+q,{method:'GET'});
  if(!Array.isArray(matches)||matches.length>500)throw Error('Invalid match batch');
  return matches;
 },
 async matchEventState(id,scope='all'){
  if(typeof id!=='string'||!id||id.length>200)throw Error('Invalid match');
  const get=(table,select,limit)=>request(table+'?'+new URLSearchParams({select,match_id:'eq.'+id,limit:String(limit)}),{method:'GET'});
  const [snapshots,locks,calls]=await Promise.all([get('push_match_snapshots','snapshot',2),scope==='official'?Promise.resolve([]):get('match_callup_locks','closed',2),scope==='official'?Promise.resolve([]):get('match_callups','player_id,selection',201)]);
  if(!Array.isArray(snapshots)||snapshots.length>1||!Array.isArray(locks)||locks.length>1||!Array.isArray(calls)||calls.length>200)throw Error('Invalid match state');
  return {previous:snapshots[0]?.snapshot??null,closed:locks[0]?.closed===true,players:calls.filter(c=>['called','starter','bench'].includes(c.selection)).map(c=>c.player_id)};
 },
 async activeMatchEvents(now=new Date()){
  const q=new URLSearchParams({select:'id,match_id,category,revision,expires_at',expires_at:'gt.'+now.toISOString(),order:'id.asc',limit:'501'});
  const rows=await request('push_match_events?'+q,{method:'GET'});
  if(!Array.isArray(rows)||rows.length>500)throw Error('Invalid event batch');
  return rows;
 },
 async upcomingMatches(now=new Date()){
  const q=new URLSearchParams({select:'id,kickoff',or:'(home_team_id.eq.3990553,away_team_id.eq.3990553)',kickoff:'gt.'+now.toISOString(),order:'kickoff.asc',limit:'11'});
  q.append('kickoff','lte.'+new Date(now.getTime()+48*3600000).toISOString());
  const rows=await request('matches?'+q,{method:'GET'});
  if(!Array.isArray(rows)||rows.length>10||rows.some(r=>typeof r.id!=='string'||!r.id||r.id.length>200||!(Date.parse(r.kickoff)>now.getTime()&&Date.parse(r.kickoff)<=now.getTime()+48*3600000)))throw Error('Invalid fixture batch');
  return [...new Set(rows.map(r=>r.id))];
 },
 rpc(name,args){
  if(!['push_attendance_candidates','claim_attendance_push','persist_push_match_events','push_match_event_candidates','claim_match_event_push'].includes(name))throw Error('RPC not allowed');
  return request('rpc/'+name,{method:'POST',body:JSON.stringify(args)});
 },
 removeExpired(id,endpoint){
  if(!/^[0-9a-f-]{36}$/i.test(id)||typeof endpoint!=='string')throw Error('Invalid subscription');
  const q=new URLSearchParams({id:'eq.'+id,endpoint:'eq.'+endpoint});
  return request('push_subscriptions?'+q,{method:'DELETE'});
 }
 };
}
