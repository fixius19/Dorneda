import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const data=JSON.parse(readFileSync('competicion.json','utf8'));
const norm=s=>s.trim().normalize('NFC').toUpperCase();
const hash=s=>createHash('sha256').update(s).digest('hex').slice(0,24);
const assert=(ok,msg)=>{if(!ok)throw new Error(msg)};
const ids=new Map(data.equipos.map(n=>[norm(n),norm(n)==='XUVENTUDE DORNEDA'?'3990553':'league-'+hash(norm(n))]));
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
console.log(JSON.stringify({reports:rows.length}));
if(process.argv.includes('--apply')){
 const url=process.env.SUPABASE_URL,key=process.env.SUPABASE_SECRET_KEY;
 assert(url==='https://vychztxbjsuimpoctlxi.supabase.co'&&key?.startsWith('sb_secret_'),'Invalid target or credentials');
 const res=await fetch(url+'/rest/v1/rpc/import_futgal_reports',{method:'POST',headers:{apikey:key,'Content-Type':'application/json'},body:JSON.stringify({p_rows:rows}),signal:AbortSignal.timeout(60000)});
 assert(res.ok,'Report import failed HTTP '+res.status);assert(await res.json()===rows.length,'Unexpected import count');console.log('Imported '+rows.length+' reports');
}
