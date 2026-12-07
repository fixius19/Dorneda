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
 async upcomingMatches(now=new Date()){
  const q=new URLSearchParams({select:'id,kickoff',or:'(home_team_id.eq.3990553,away_team_id.eq.3990553)',kickoff:'gt.'+now.toISOString(),order:'kickoff.asc',limit:'11'});
  q.append('kickoff','lte.'+new Date(now.getTime()+48*3600000).toISOString());
  const rows=await request('matches?'+q,{method:'GET'});
  if(!Array.isArray(rows)||rows.length>10||rows.some(r=>typeof r.id!=='string'||!r.id||r.id.length>200||!(Date.parse(r.kickoff)>now.getTime()&&Date.parse(r.kickoff)<=now.getTime()+48*3600000)))throw Error('Invalid fixture batch');
  return [...new Set(rows.map(r=>r.id))];
 },
 rpc(name,args){
  if(!['push_attendance_candidates','claim_attendance_push'].includes(name))throw Error('RPC not allowed');
  return request('rpc/'+name,{method:'POST',body:JSON.stringify(args)});
 },
 removeExpired(id,endpoint){
  if(!/^[0-9a-f-]{36}$/i.test(id)||typeof endpoint!=='string')throw Error('Invalid subscription');
  const q=new URLSearchParams({id:'eq.'+id,endpoint:'eq.'+endpoint});
  return request('push_subscriptions?'+q,{method:'DELETE'});
 }
 };
}
