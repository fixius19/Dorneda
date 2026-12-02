'use strict';
const {createHash}=require('node:crypto');
const assert=(ok,msg)=>{if(!ok)throw Error(msg)};
const norm=s=>String(s||'').normalize('NFC').replace(/["“”«»]/g,'').replace(/\s+/g,' ').trim().toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
function buildCupSnapshot(fixtures,reports,leagueTeams,extractedAt){
 assert(Number.isFinite(Date.parse(extractedAt)),'Invalid extraction date');
 const existing=new Map(),teams=new Map(),matches=[],payloads=[],used=new Set(),reportIds=new Set();
 for(const t of leagueTeams){const n=norm(t.name);assert(t.id&&n&&!existing.has(n),'Ambiguous league team');existing.set(n,t.id);}
 const team=t=>{
  assert(/^\d+$/.test(t.id)&&norm(t.name),'Invalid official team');
  const id=existing.get(norm(t.name))||'futgal-'+t.id;
  const previous=teams.get(t.id);
  assert(!previous||previous.id===id&&norm(previous.name)===norm(t.name),'Conflicting official team');
  teams.set(t.id,{id,name:t.name,officialId:t.id,crest:t.crest||null});return id;
 };
 for(const f of fixtures){
  assert(Number.isInteger(f.round)&&f.round>=1&&f.round<=6,'Invalid cup phase');
  const h=team(f.home),a=team(f.away);assert(h!==a,'Same team');
  const id='2026-2027-copa1-'+hash(f.round+':'+f.home.id+':'+f.away.id);
  assert(!used.has(id),'Duplicate fixture');used.add(id);
  let reportId=null,acta=null;
  if(f.report){
   const u=new URL(f.report);reportId=u.searchParams.get('CodActa');
   assert(u.origin==='https://www.futgal.es'&&u.pathname==='/pnfg/NPcd/NFG_CmpPartido'&&/^\d+$/.test(reportId)&&!reportIds.has(reportId),'Invalid report reference');
   reportIds.add(reportId);acta=reports.get(reportId);
   assert(acta&&acta.temporada==='2026-2027'&&norm(acta.local)===norm(f.home.name)&&norm(acta.visitante)===norm(f.away.name)&&acta.fecha===f.dateTime[0],'Report identity mismatch');
   assert([acta.resultado?.local,acta.resultado?.visitante].every(x=>Number.isInteger(x)&&x>=0),'Invalid report score');
   if(f.scores.length===2&&f.scores.every(Number.isInteger))assert(acta.resultado.local===f.scores[0]&&acta.resultado.visitante===f.scores[1],'Calendar score mismatch');
   payloads.push({match_id:id,official_report_id:reportId,payload:{...acta,url:f.report},source_extracted_at:extractedAt});
  }
  matches.push({id,competition_id:'2026-2027-copa1',round_number:f.round,home_team_id:h,away_team_id:a,kickoff:null,home_score:acta?.resultado.local??null,away_score:acta?.resultado.visitante??null,official_report_id:reportId,status:acta?'FINALIZADO':/suspend/i.test(f.status)?'SUSPENDIDO':'scheduled',venue:f.venue||null,referee:acta?.arbitro||null,report_url:f.report||null,source_date:f.dateTime[0]||null,source_time:f.dateTime[1]||null});
 }
 assert(reportIds.size===reports.size,'Unlinked report');
 assert(new Set([...teams.values()].map(t=>t.id)).size===teams.size,'Multiple official teams mapped to one database team');
 return {teams:[...teams.values()],matches,reports:payloads};
}
module.exports={buildCupSnapshot};
