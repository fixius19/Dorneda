const apply=process.argv.includes('--apply');
if(!apply){console.log('Dry run: no database writes');process.exit(0);}
const url=process.env.SUPABASE_URL;
const key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_')) throw Error('Invalid test project credentials');
async function request(path,body){
 const res=await fetch(url+'/rest/v1/'+path,{method:'POST',headers:{apikey:key,'Content-Type':'application/json',Prefer:'return=minimal'},body:JSON.stringify(body),signal:AbortSignal.timeout(60000)});
 if(!res.ok) throw Error('HTTP '+res.status);
 return res;
}
try{
 await request('rpc/normalize_futgal_pipeline',{});
 console.log('Normalization completed');
}catch(e){
 try{
 await request('sync_runs',{status:'failed',finished_at:new Date().toISOString(),details:{phase:'normalization',reason:e.message.startsWith('HTTP ')?e.message:'transport_or_timeout',outcome:'unconfirmed'}});
 }catch{console.error('Unable to persist failure record');}
 console.error('Normalization failed or outcome unconfirmed');
 process.exitCode=1;
}
