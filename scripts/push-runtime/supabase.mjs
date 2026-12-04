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
