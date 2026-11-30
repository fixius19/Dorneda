import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const league=JSON.parse(readFileSync('competicion.json','utf8'));
const data=JSON.parse(readFileSync('clasificacion-oficial.json','utf8'));
const ids=new Map(league.equipos.map(n=>[norm(n),norm(n)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(n))]));
const rows=data.filas.map(p=>({competition_id:'2026-2027-liga',team_id:ids.get(norm(p.equipo)),position:p.pos,played:p.pj,points:p.pts,updated_at:data.fechaExtraccion,wins:p.g,draws:p.e,losses:p.p,goals_for:p.gf,goals_against:p.gc,goal_difference:p.dg,points_adjustment:p.ajustePuntos,source_round:data.jornada,source:p.fuente}));
assert(league.temporada==='2026-2027'&&ids.size===16&&data.fuente==='FUTGAL'&&Number.isFinite(Date.parse(data.fechaExtraccion)),'Invalid source');
assert(rows.length===16&&new Set(rows.map(r=>r.team_id)).size===16&&new Set(rows.map(r=>r.position)).size===16&&rows.every(r=>r.team_id&&Number.isInteger(r.position)&&r.position>=1&&r.position<=16&&[r.played,r.wins,r.draws,r.losses,r.goals_for,r.goals_against].every(v=>Number.isInteger(v)&&v>=0)&&Number.isInteger(r.points)&&r.played===r.wins+r.draws+r.losses&&r.goal_difference===r.goals_for-r.goals_against),'Invalid standings');
console.log(JSON.stringify({standings:rows.length,round:data.jornada}));
if(process.argv.includes('--apply')){
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 assert(url==='https://vychztxbjsuimpoctlxi.supabase.co'&&key?.startsWith('sb_secret_'),'Invalid target or credentials');
 const res=await fetch(url+'/rest/v1/rpc/import_futgal_standings',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_rows:rows}),signal:AbortSignal.timeout(60000)});
 assert(res.ok,'Standings import failed HTTP '+res.status);assert(await res.json()===16,'Unexpected import count');console.log('Imported 16 standings');
}
