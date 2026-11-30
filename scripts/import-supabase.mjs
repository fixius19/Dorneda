import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const data=JSON.parse(readFileSync('competicion.json','utf8'));
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
assert(data.temporada==='2026-2027' && data.totalEquipos===16 && data.jornadas.length===30,'Unexpected competition');
const teams=data.equipos.map(name=>({id:norm(name)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(name)),name}));
const ids=new Map(teams.map(t=>[norm(t.name),t.id]));
assert(ids.size===16 && teams.some(t=>t.id==='3990553'),'Invalid teams');
const matches=[];const rounds=new Set();const reports=new Set();const pairs=new Set();
for(const j of data.jornadas){
 assert(Number.isInteger(j.numero)&&j.numero>=1&&j.numero<=30&&!rounds.has(j.numero)&&j.partidos.length===8,'Invalid round');rounds.add(j.numero);
 const used=new Set();
 for(const p of j.partidos){
 const h=ids.get(norm(p.local)),a=ids.get(norm(p.visitante));
 assert(h&&a&&h!==a&&!used.has(h)&&!used.has(a),'Invalid fixture');used.add(h);used.add(a);
 const pair=h+':'+a;assert(!pairs.has(pair),'Duplicate fixture');pairs.add(pair);
 const url=p.acta?.url??null;const report=url?new URL(url).searchParams.get('CodActa')??new URL(url).searchParams.get('cod_acta'):null;
 if(report){assert(!reports.has(report),'Duplicate report');reports.add(report);}
 const hs=p.resultado?.local??null,as=p.resultado?.visitante??null;
 assert((hs===null&&as===null)||(Number.isInteger(hs)&&hs>=0&&Number.isInteger(as)&&as>=0),'Invalid score');
 if(p.estado==='FINALIZADO')assert(report&&hs!==null,'Finished match without report or score');
 matches.push({id:'2026-2027-liga-'+hash(pair),competition_id:'2026-2027-liga',round_number:j.numero,home_team_id:h,away_team_id:a,kickoff:null,home_score:hs,away_score:as,official_report_id:report,status:p.estado||'scheduled',venue:p.campo??null,referee:p.acta?.arbitro??null,report_url:url,source_date:p.fecha??null,source_time:p.hora??null});
 }}
assert(matches.length===240&&reports.size===data.totalActasIntegradas,'Invalid totals');
console.log(JSON.stringify({teams:teams.length,matches:matches.length,reports:reports.size,mode:process.argv.includes('--apply')?'apply':'dry-run'}));
if(process.argv.includes('--apply')){
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 assert(url==='https://vychztxbjsuimpoctlxi.supabase.co'&&key?.startsWith('sb_secret_'),'Invalid target or credentials');
 const res=await fetch(url+'/rest/v1/rpc/import_futgal_league',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_teams:teams,p_matches:matches}),signal:AbortSignal.timeout(60000)});
 assert(res.ok,'Import failed HTTP '+res.status);console.log(await res.json());
}
