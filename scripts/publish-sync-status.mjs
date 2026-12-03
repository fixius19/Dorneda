const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_'))throw Error('Invalid target');
const r=await fetch(url+'/rest/v1/sports_sync_status',{method:'POST',headers:{apikey:key,'Content-Type':'application/json',Prefer:'resolution=merge-duplicates'},body:JSON.stringify({id:'futgal',completed_at:new Date().toISOString()}),signal:AbortSignal.timeout(15000)});
if(!r.ok)throw Error('Synchronization status write failed HTTP '+r.status);
console.log('Public completion timestamp updated');
