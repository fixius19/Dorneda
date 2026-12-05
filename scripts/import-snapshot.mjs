import {officialKickoff} from './official-kickoff.mjs';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const fixtureKey=s=>s.trim().normalize('NFD').replace(/[\u0300-\u036f]/g,'').toUpperCase().replace(/[^A-Z0-9]+/g,' ').trim();
function teamLookup(names,norm,hash){
 const exact=new Map(names.map(n=>[norm(n),norm(n)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(n))]));
 const aliases=new Map();
 for(const [name,id] of exact){const k=fixtureKey(name);if(aliases.has(k)&&aliases.get(k)!==id)throw Error('Ambiguous team alias: '+k);aliases.set(k,id);}
 return {size:exact.size,get:name=>exact.get(name)??aliases.get(fixtureKey(name))};
}
function league(){
const data=JSON.parse(readFileSync('competicion.json','utf8'));
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
assert(data.temporada==='2026-2027' && data.totalEquipos===16 && data.jornadas.length===30,'Unexpected competition');
const teams=data.equipos.map(name=>({id:norm(name)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(name)),name}));
const ids=teamLookup(data.equipos,norm,hash);
assert(ids.size===16 && teams.some(t=>t.id==='3990553'),'Invalid teams');
const matches=[];const rounds=new Set();const reports=new Set();const pairs=new Set();
for(const j of data.jornadas){
 assert(Number.isInteger(j.numero)&&j.numero>=1&&j.numero<=30&&!rounds.has(j.numero)&&j.partidos.length===8,'Invalid round');rounds.add(j.numero);
 const used=new Set();
 for(const p of j.partidos){
 const h=ids.get(norm(p.local)),a=ids.get(norm(p.visitante));
 assert(h&&a&&h!==a&&!used.has(h)&&!used.has(a),`Invalid fixture J${j.numero}: ${JSON.stringify([p.local,p.visitante])}; reason=${!h||!a?'unknown team':h===a?'same team':'repeated team'}`);used.add(h);used.add(a);
 const pair=h+':'+a;assert(!pairs.has(pair),'Duplicate fixture');pairs.add(pair);
 const url=p.acta?.url??null;const report=url?new URL(url).searchParams.get('CodActa')??new URL(url).searchParams.get('cod_acta'):null;
 if(report){assert(!reports.has(report),'Duplicate report');reports.add(report);}
 const hs=p.resultado?.local??null,as=p.resultado?.visitante??null;
 assert((hs===null&&as===null)||(Number.isInteger(hs)&&hs>=0&&Number.isInteger(as)&&as>=0),'Invalid score');
 if(p.estado==='FINALIZADO')assert(report&&hs!==null,'Finished match without report or score');
 matches.push({id:'2026-2027-liga-'+hash(pair),competition_id:'2026-2027-liga',round_number:j.numero,home_team_id:h,away_team_id:a,kickoff:officialKickoff(p.fecha,p.hora),home_score:hs,away_score:as,official_report_id:report,status:p.estado||'scheduled',venue:p.campo??null,referee:p.acta?.arbitro??null,report_url:url,source_date:p.fecha??null,source_time:p.hora??null});
 }}
assert(matches.length===240&&reports.size===data.totalActasIntegradas,'Invalid totals');
return {teams,matches};
}
function reports(){
const data=JSON.parse(readFileSync('competicion.json','utf8'));
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const ids=teamLookup(data.equipos,norm,hash);
assert(data.temporada==='2026-2027'&&ids.size===16&&Number.isFinite(Date.parse(data.fechaExtraccion)),'Invalid source');
const rows=[];
for(const j of data.jornadas)for(const p of j.partidos){
 if(!p.acta?.url)continue;
 const h=ids.get(norm(p.local)),a=ids.get(norm(p.visitante));
 const u=new URL(p.acta.url),id=u.searchParams.get('CodActa')??u.searchParams.get('cod_acta');
 assert(h&&a&&h!==a&&id&&u.hostname==='www.futgal.es','Invalid report');
 rows.push({match_id:'2026-2027-liga-'+hash(h+':'+a),official_report_id:id,payload:p.acta,source_extracted_at:data.fechaExtraccion});
}
assert(rows.length>0&&rows.length===data.totalActasIntegradas&&new Set(rows.map(r=>r.match_id)).size===rows.length&&new Set(rows.map(r=>r.official_report_id)).size===rows.length,'Invalid report totals');
return rows;
}
function standings(){
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const league=JSON.parse(readFileSync('competicion.json','utf8'));
const data=JSON.parse(readFileSync('clasificacion-oficial.json','utf8'));
const ids=teamLookup(league.equipos,norm,hash);
const rows=data.filas.map(p=>({competition_id:'2026-2027-liga',team_id:ids.get(norm(p.equipo)),position:p.pos,played:p.pj,points:p.pts,updated_at:data.fechaExtraccion,wins:p.g,draws:p.e,losses:p.p,goals_for:p.gf,goals_against:p.gc,goal_difference:p.dg,points_adjustment:p.ajustePuntos,source_round:data.jornada,source:p.fuente}));
assert(league.temporada==='2026-2027'&&ids.size===16&&data.fuente==='FUTGAL'&&Number.isFinite(Date.parse(data.fechaExtraccion)),'Invalid source');
assert(rows.length===16&&new Set(rows.map(r=>r.team_id)).size===16&&new Set(rows.map(r=>r.position)).size===16&&rows.every(r=>r.team_id&&Number.isInteger(r.position)&&r.position>=1&&r.position<=16&&[r.played,r.wins,r.draws,r.losses,r.goals_for,r.goals_against].every(v=>Number.isInteger(v)&&v>=0)&&Number.isInteger(r.points)&&r.played===r.wins+r.draws+r.losses&&r.goal_difference===r.goals_for-r.goals_against),'Invalid standings');
return rows;
}
const {teams,matches}=league();
const p_reports=reports(),p_standings=standings();
const payload={p_teams:teams,p_matches:matches,p_reports,p_standings};
console.log(JSON.stringify({teams:teams.length,matches:matches.length,reports:p_reports.length,standings:p_standings.length}));
if(process.argv.includes('--apply')){
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 if(url!=='https://vychztxbjsuimpoctlxi.supabase.co'||!key?.startsWith('sb_secret_')) throw Error('Invalid target or credentials');
 try{
 const res=await fetch(url+'/rest/v1/rpc/import_futgal_snapshot',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify(payload),signal:AbortSignal.timeout(60000)});
 if(!res.ok) throw Error('HTTP '+res.status);
 console.log('Snapshot imported');
 }catch(e){
 try{const log=await fetch(url+'/rest/v1/sync_runs',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({status:'failed',finished_at:new Date().toISOString(),details:{phase:'snapshot',outcome:'unconfirmed'}}),signal:AbortSignal.timeout(10000)});if(!log.ok)throw Error();}catch{console.error('Failure log unavailable');}
 throw e;
 }
}else console.log('Dry run: no writes');
