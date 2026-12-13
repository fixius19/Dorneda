import {dueDornedaLiveRefreshOffset} from './dorneda-live-window.mjs';
import {writeFile} from 'node:fs/promises';

const url=process.env.SUPABASE_URL;
const key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_')) throw Error('Invalid Supabase target or credentials');
const now=Date.now();
const params=new URLSearchParams({
 select:'id,round_number,kickoff,status,home_score,away_score',
 competition_id:'eq.2026-2027-liga',
 or:'(home_team_id.eq.3990553,away_team_id.eq.3990553)',
 kickoff:'gte.'+new Date(now-151*60000).toISOString(),
 order:'kickoff.desc',
 limit:'5'
});
const headers={apikey:key,Authorization:'Bearer '+key};
const res=await fetch(url+'/rest/v1/matches?'+params,{headers,signal:AbortSignal.timeout(15000)});
if(!res.ok) throw Error('Could not inspect Dorneda fixtures: HTTP '+res.status);
const matches=await res.json();
let due=null;
for(const match of matches){
 if(['FINALIZADO','SUSPENDIDO'].includes(String(match.status||'').toUpperCase())||!match.kickoff)continue;
 const elapsed=(now-Date.parse(match.kickoff))/60000;
 const slot=dueDornedaLiveRefreshOffset(elapsed);
 if(slot!==null){due={match,slot};break;}
}
const output=process.env.GITHUB_OUTPUT;
if(!output)throw Error('GITHUB_OUTPUT is unavailable');
if(!due){
 await writeFile(output,'match_id=\nround_number=\noffset_minutes=\n','utf8');
 console.log('No live refresh slot is due.');
 process.exit(0);
}
const claim=await fetch(url+'/rest/v1/rpc/claim_dorneda_live_refresh',{
 method:'POST',headers:{...headers,'Content-Type':'application/json'},
 body:JSON.stringify({p_match_id:due.match.id,p_offset_minutes:due.slot}),
 signal:AbortSignal.timeout(15000)
});
if(!claim.ok)throw Error('Could not reserve live refresh slot: HTTP '+claim.status);
const reserved=await claim.json();
if(reserved!==true){
 await writeFile(output,'match_id=\nround_number=\noffset_minutes=\n','utf8');
 console.log('Refresh slot already claimed; duplicate prevented.');
 process.exit(0);
}
await writeFile(output,`match_id=${due.match.id}\nround_number=${due.match.round_number}\noffset_minutes=${due.slot}\n`,'utf8');
console.log(`Reserved Dorneda match ${due.match.id}, J${due.match.round_number}, +${due.slot} min.`);
