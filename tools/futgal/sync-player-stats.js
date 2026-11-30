const {chromium}=require('playwright');
const {refreshStats}=require('./stats-cache');
const fs=require('node:fs');
async function main(){
 const apply=process.argv.includes('--apply');
 const targetFile=process.argv.find(a=>a.startsWith('--targets='))?.slice(10);
 if(!targetFile) throw Error('Explicit targets file required');
 const targets=JSON.parse(fs.readFileSync(targetFile,'utf8'));
 if(!Array.isArray(targets)||targets.length>500) throw Error('Invalid targets');
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 if(apply&&(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_'))) throw Error('Invalid test credentials');
 let cache={};
 if(apply){
 const res=await fetch(url+'/rest/v1/futgal_player_stats?select=*',{headers:{apikey:key},signal:AbortSignal.timeout(30000)});
 if(!res.ok) throw Error('Cache unavailable');
 for(const row of await res.json()) cache[JSON.stringify([row.futgal_id,row.competition_id,row.team_id])]={...row,schemaVersion:1};
 }
 const browser=await chromium.launch({headless:true});
 try{
 const context=await browser.newContext();
 const result=await refreshStats(context,targets,cache);
 const rows=Object.entries(result.cache).filter(([k,v])=>v!==cache[k]).map(([,v])=>{const {schemaVersion,...row}=v;return row;});
 console.log(JSON.stringify({attempted:result.attempted,validated:rows.length,failed:result.failures.length,apply}));
 if(result.failures.length) throw Error('Statistics batch incomplete');
 if(apply&&rows.length){
 const res=await fetch(url+'/rest/v1/rpc/import_futgal_player_stats',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_rows:rows}),signal:AbortSignal.timeout(60000)});
 if(!res.ok) throw Error('Statistics import failed HTTP '+res.status);
 console.log(JSON.stringify({imported:await res.json()}));
 }
 }finally{await browser.close();}
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
