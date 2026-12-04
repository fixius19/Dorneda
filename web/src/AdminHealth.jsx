import React,{useEffect,useState} from 'react';
export default function AdminHealth({db}){
 const [state,S]=useState(null),[busy,B]=useState(true),[revision,R]=useState(0);
 useEffect(()=>{let active=true;B(true);S(null);async function load(){
 try{
 const auth=await db.rpc('is_dorneda_admin');
 if(auth.error||auth.data!==true)throw Error('Acceso no autorizado');
 const start=performance.now();
 const results=await Promise.allSettled([db.from('matches').select('id').limit(1),db.functions.invoke('futgal-sync',{body:{action:'health'}}),...['league','cup'].map(c=>db.from('futgal_run_metrics').select('run_id,run_attempt,recorded_at,reused,requested,retried,elapsed_seconds').eq('competition',c).order('recorded_at',{ascending:false}).limit(20))]);
 if(!active)return;
 const database=results[0].status==='fulfilled'&&!results[0].value.error;
 const sync=results[1].status==='fulfilled'&&!results[1].value.error&&typeof results[1].value.data?.active==='boolean'?results[1].value.data:null;
 const metrics=Object.fromEntries(['league','cup'].map((c,i)=>[c,results[i+2].status==='fulfilled'&&!results[i+2].value.error?results[i+2].value.data:null]));
 S({database,sync,metrics,elapsed:Math.round(performance.now()-start),checked:new Date()});
 }catch{if(active)S({denied:true})}finally{if(active)B(false)}
 }load();return()=>{active=false}},[db,revision]);
 const [competition,C]=useState('league');
 const selected=competition==='cup'?state?.sync?.cupHistory:state?.sync?.history;
 const history=Array.isArray(selected)?selected:[];
 const completed=history.filter(r=>r.status==='completed');
 const failures=completed.filter(r=>r.conclusion==='failure').length;
 const durations=completed.filter(r=>r.conclusion==='success'&&Number.isFinite(r.elapsedSeconds)).map(r=>r.elapsedSeconds);
 const average=durations.length?Math.round(durations.reduce((a,b)=>a+b,0)/durations.length):null;
 const duration=n=>Number.isFinite(n)?Math.floor(n/60)+' min '+n%60+' s':'—';
 const samples=state?.metrics?.[competition];
 const latest=samples?.[0];
 const ratio=r=>r.reused+r.requested?Math.round(100*r.reused/(r.reused+r.requested)):null;
 const maxDuration=Math.max(1,...(samples||[]).map(r=>r.elapsed_seconds));
 const last=state?.sync?.lastSuccess;const age=last?(Date.now()-Date.parse(last))/3600000:null;
 return <section className="sports-report"><h2>Salud de la aplicación</h2><p>Diagnóstico de solo lectura. No inicia sincronizaciones ni modifica datos.</p><button disabled={busy} onClick={()=>R(n=>n+1)}>Actualizar diagnóstico</button>{busy&&<p role="status">Comprobando servicios…</p>}{state?.denied&&<p role="alert">No se pudo verificar el acceso administrativo.</p>}{state&&!state.denied&&<><section className="metrics"><article><small>Consulta de partidos</small><strong>{state.database?'Operativa':'No disponible'}</strong></article><article><small>Servicio Futgal</small><strong>{!state.sync?'No disponible':state.sync.active?'En curso':'Sin ejecución activa'}</strong></article><article><small>Último éxito informado</small><strong>{age===null||!Number.isFinite(age)?'Sin información':age>48?'Revisar':'Reciente'}</strong></article></section><p>Última sincronización correcta informada: {last?new Date(last).toLocaleString('es-ES'):'Sin información'}</p><p>Tiempo de comprobación conjunta: {state.elapsed} ms (no es la duración de la sincronización).</p><h3>Historial de sincronizaciones</h3><div className="admin-tabs"><button aria-pressed={competition==='league'} onClick={()=>C('league')}>Liga</button><button aria-pressed={competition==='cup'} onClick={()=>C('cup')}>Copa</button></div><section className="metrics"><article><small>Ejecuciones consultadas</small><strong>{history.length}</strong></article><article><small>Fallidas</small><strong>{failures}</strong></article><article><small>Duración media de éxitos</small><strong>{duration(average)}</strong></article></section>{!history.length?<p>Historial no disponible.</p>:<div className="table"><table><thead><tr><th>Inicio</th><th>Estado</th><th>Duración aproximada</th></tr></thead><tbody>{history.map(r=><tr key={r.id}><td>{r.startedAt?new Date(r.startedAt).toLocaleString('es-ES'):'—'}</td><td>{r.status!=='completed'?'En curso o pendiente':({success:'Correcta',failure:'Error',cancelled:'Cancelada',skipped:'Omitida'}[r.conclusion]||'Otro estado')}</td><td>{duration(r.elapsedSeconds)}</td></tr>)}</tbody></table></div>}<p><small>{competition==='cup'?'Hasta 20 ejecuciones programadas de Copa; se excluyen las manuales porque no se distingue si escribieron datos.':'Hasta 20 ejecuciones de Liga con escritura solicitada.'} Entre las 30 últimas consultadas. Duración aproximada según fechas de GitHub, no tiempo exclusivo de extracción.</small></p><h3>Eficiencia de la caché · {competition==='league'?'Liga':'Copa'}</h3>{samples===null?<p role="status">Métricas no disponibles.</p>:!latest?<p>Aún no hay mediciones registradas.</p>:<><section className="metrics"><article><small>Reutilización última ejecución</small><strong>{ratio(latest)===null?'—':ratio(latest)+'%'}</strong></article><article><small>Actas reutilizadas</small><strong>{latest.reused}</strong></article><article><small>Actas solicitadas</small><strong>{latest.requested}</strong></article><article><small>Segunda pasada</small><strong>{latest.retried??'—'}</strong></article></section><h4>Evolución de las últimas {samples.length} mediciones</h4>{[...samples].reverse().map(r=><article key={r.run_id+':'+r.run_attempt} style={{marginBottom:12}}><small>{new Date(r.recorded_at).toLocaleString('es-ES')} · {duration(r.elapsed_seconds)} · {ratio(r)===null?'Sin actas':ratio(r)+'% reutilizadas'}</small><div style={{height:10,background:'rgba(128,128,128,.2)',borderRadius:5,overflow:'hidden'}}><div style={{height:'100%',width:(100*r.elapsed_seconds/maxDuration)+'%',background:'#b91c1c'}}/></div></article>)}<p><small>{competition==='league'?'Duración del trabajo de Liga hasta el registro de métricas.':'Duración del extractor e importación de Copa.'} No se comparan directamente ambas duraciones. La reutilización no equivale a tiempo ahorrado.</small></p></>}<small>Comprobado: {state.checked.toLocaleString('es-ES')}</small></>}</section>
}
