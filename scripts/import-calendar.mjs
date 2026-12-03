import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {officialKickoff} from './official-kickoff.mjs';
const assert=(ok,msg)=>{if(!ok)throw Error(msg)};
const norm=s=>typeof s==='string'?s.trim().normalize('NFC').toUpperCase():'';
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const team=s=>norm(s)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(s));
export function buildCalendarUpdate(data){
 assert(data.competition==='2026-2027-liga'&&Number.isFinite(Date.parse(data.extractedAt)),'Invalid source');
 assert(Array.isArray(data.rounds)&&data.rounds.length>0&&data.rounds.length<=30,'Invalid rounds');
 const rounds=new Set(),ids=new Set(),rows=[];
 for(const j of data.rounds){
  assert(Number.isInteger(j.numero)&&j.numero>=1&&j.numero<=30&&!rounds.has(j.numero)&&Array.isArray(j.partidos)&&j.partidos.length===8,'Invalid round');
  rounds.add(j.numero);const used=new Set();
  for(const p of j.partidos){
   assert(norm(p.local)&&norm(p.visitante),'Missing team');
   const h=team(p.local),a=team(p.visitante),id='2026-2027-liga-'+hash(h+':'+a);
   assert(h!==a&&!used.has(h)&&!used.has(a)&&!ids.has(id),'Duplicate fixture');
   used.add(h);used.add(a);ids.add(id);
   const kickoff=officialKickoff(p.fecha,p.hora);
   rows.push({id,round_number:j.numero,home_team_id:h,away_team_id:a,kickoff,source_date:kickoff?p.fecha:null,source_time:kickoff?p.hora:null,venue:typeof p.campo==='string'?p.campo.trim()||null:null});
  }
 }
 return rows;
}
if(process.argv[1]&&import.meta.url===new URL('file:'+process.argv[1]).href){
 const data=JSON.parse(readFileSync('tools/futgal/calendar-update.json','utf8'));
 const rows=buildCalendarUpdate(data);
 console.log(JSON.stringify({rounds:data.rounds.length,matches:rows.length}));
 if(process.argv.includes('--apply')){
  const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
  assert(url==='https://vychztxbjsuimpoctlxi.supabase.co'&&key?.startsWith('sb_secret_'),'Invalid target');
  const r=await fetch(url+'/rest/v1/rpc/import_dorneda_calendar',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_rows:rows}),signal:AbortSignal.timeout(30000)});
  assert(r.ok,'Calendar import HTTP '+r.status);console.log('Calendar updated');
 }else console.log('Dry run: no writes');
}
