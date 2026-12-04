import {readFileSync} from 'node:fs';
const [competition,file,started]=process.argv.slice(2);
try{
 if(!['league','cup'].includes(competition)||process.env.GITHUB_REF!=='refs/heads/dorneda-v2'||process.env.GITHUB_REPOSITORY!=='fixius19/Dorneda')throw Error('Invalid context');
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_'))throw Error('Invalid target');
 const rows=readFileSync(file,'utf8').split(/\r?\n/).flatMap(line=>{try{return [JSON.parse(line)]}catch{return []}});
 const m=rows.findLast(r=>competition==='league'?r?.reportMetrics===true&&r.competition==='league':Number.isInteger(r?.activeRound)&&Number.isInteger(r.downloaded)&&Number.isInteger(r.reused));
 const elapsed=competition==='league'?Math.floor(Date.now()/1000)-Number(started):Math.round(rows.findLast(r=>Number.isFinite(r?.discoveryElapsedMs))?.discoveryElapsedMs/1000);
 const payload={competition,run_id:Number(process.env.GITHUB_RUN_ID),run_attempt:Number(process.env.GITHUB_RUN_ATTEMPT),reused:m?.reused,requested:competition==='league'?m?.requested:m?.downloaded,retried:competition==='league'?m?.retried:null,elapsed_seconds:elapsed};
 for(const k of ['run_id','run_attempt','reused','requested','elapsed_seconds'])if(!Number.isSafeInteger(payload[k])||payload[k]<0)throw Error('Invalid metrics');
 if(payload.run_id<1||payload.run_attempt<1||payload.reused>10000||payload.requested>10000||elapsed>86400||competition==='league'&&(!Number.isInteger(payload.retried)||payload.retried<0||payload.retried>payload.requested))throw Error('Invalid metrics bounds');
 const response=await fetch(url+'/rest/v1/futgal_run_metrics',{method:'POST',headers:{apikey:key,'Content-Type':'application/json',Prefer:'resolution=merge-duplicates'},body:JSON.stringify(payload),signal:AbortSignal.timeout(10000),redirect:'error'});
 if(!response.ok)throw Error('Metrics storage unavailable');
 console.log('Aggregate metrics recorded');
}catch{console.log('::warning::Synchronization metrics unavailable; sporting import unaffected');}
