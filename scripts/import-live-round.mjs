import {readFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
import {officialKickoff} from './official-kickoff.mjs';
import {teamLookup} from './league-team-lookup.mjs';

const url=process.env.SUPABASE_URL;
const key=process.env.SUPABASE_SECRET_KEY;
if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_')) throw Error('Invalid Supabase target or credentials');

const data=JSON.parse(await readFile('tools/futgal/competicion.json','utf8'));
const round=Number(data.jornadasObjetivoRapido?.[0]);
const jornada=data.jornadas.find(j=>Number(j.numero)===round);
if(!Number.isInteger(round)||!jornada||jornada.partidos.length!==8) throw Error('Invalid live round snapshot');

const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const ids=teamLookup(data.equipos,norm,hash);
if(ids.size!==16) throw Error('Invalid team mapping');

const allFixtures=jornada.partidos.map(p=>{
 const home=ids.get(norm(p.local)),away=ids.get(norm(p.visitante));
 if(!home||!away||home===away) throw Error('Unknown or invalid team in round');
 const pair=home+':'+away;
 return {id:'2026-2027-liga-'+hash(pair),p,home,away};
});
if(new Set(allFixtures.map(x=>x.id)).size!==8) throw Error('Duplicate fixture IDs');
const own=allFixtures.filter(x=>x.home==='3990553'||x.away==='3990553');
if(own.length!==1) throw Error('The active round must contain exactly one Dorneda fixture');
const targetId=process.env.FUTGAL_TARGET_MATCH_ID||'';
const fixtures=targetId?allFixtures.filter(x=>x.id===targetId):allFixtures;
if(targetId&&(fixtures.length!==1||!own.some(x=>x.id===targetId))) throw Error('Requested target is not the Dorneda fixture in this round');

const headers={apikey:key,'Content-Type':'application/json'};
const query=await fetch(url+'/rest/v1/matches?select=id,status,home_score,away_score,kickoff,source_date,source_time,venue&id=in.('+fixtures.map(x=>x.id).join(',')+')',{headers,signal:AbortSignal.timeout(20000)});
if(!query.ok) throw Error('Could not read current round: HTTP '+query.status);
const current=await query.json();
if(current.length!==fixtures.length) throw Error('The database does not contain all selected matches of this round');
const currentById=new Map(current.map(x=>[x.id,x]));

let updatedCount=0;
const results=await Promise.all(fixtures.map(async ({id,p})=>{
 const old=currentById.get(id);
 if(String(old.status||'').toUpperCase()==='FINALIZADO') return old;
 const payload={
  source_date:p.fecha??undefined,
  source_time:p.hora??undefined,
  kickoff:officialKickoff(p.fecha,p.hora)??undefined,
  venue:p.campo??undefined
 };
 if(p.resultado&&Number.isInteger(p.resultado.local)&&Number.isInteger(p.resultado.visitante)){
  payload.home_score=p.resultado.local;
  payload.away_score=p.resultado.visitante;
 }
 if(p.estado==='FINALIZADO') payload.status='FINALIZADO';
 Object.keys(payload).forEach(k=>payload[k]===undefined&&delete payload[k]);
 const filters=new URLSearchParams({id:'eq.'+id});
 filters.set('status',old.status==null?'is.null':'eq.'+old.status);
 filters.set('home_score',old.home_score==null?'is.null':'eq.'+old.home_score);
 filters.set('away_score',old.away_score==null?'is.null':'eq.'+old.away_score);
 filters.set('kickoff',old.kickoff==null?'is.null':'eq.'+old.kickoff);
 filters.set('source_date',old.source_date==null?'is.null':'eq.'+old.source_date);
 filters.set('source_time',old.source_time==null?'is.null':'eq.'+old.source_time);
 filters.set('venue',old.venue==null?'is.null':'eq.'+old.venue);
 const res=await fetch(url+'/rest/v1/matches?'+filters.toString(),{
  method:'PATCH',headers:{...headers,Prefer:'return=representation'},body:JSON.stringify(payload),signal:AbortSignal.timeout(20000)
 });
 if(!res.ok) throw Error('Failed to update '+id+': HTTP '+res.status);
 const rows=await res.json();
 if(rows.length===1){updatedCount++;return rows[0];}
 const latestRes=await fetch(url+'/rest/v1/matches?select=id,status,home_score,away_score,kickoff,source_date,source_time,venue&id=eq.'+encodeURIComponent(id),{headers,signal:AbortSignal.timeout(15000)});
 if(!latestRes.ok) throw Error('Could not verify concurrent update for '+id);
 const latest=await latestRes.json();
 if(latest.length===1&&(String(latest[0].status||'').toUpperCase()==='FINALIZADO'||latest[0].status!==old.status||latest[0].home_score!==old.home_score||latest[0].away_score!==old.away_score||latest[0].kickoff!==old.kickoff||latest[0].source_date!==old.source_date||latest[0].source_time!==old.source_time||latest[0].venue!==old.venue)) return latest[0];
 throw Error('Update was not confirmed for '+id);
}));
console.log(JSON.stringify({round,scope:targetId?'DORNEDA_ONLY':'ROUND',selected:results.length,updated:updatedCount,dornedaMatch:own[0].id,finished:results.filter(x=>x.status==='FINALIZADO').length}));
