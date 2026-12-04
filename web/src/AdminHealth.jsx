import React,{useEffect,useState} from 'react';
export default function AdminHealth({db}){
 const [state,S]=useState(null),[busy,B]=useState(true),[revision,R]=useState(0);
 useEffect(()=>{let active=true;B(true);S(null);async function load(){
 try{
 const auth=await db.rpc('is_dorneda_admin');
 if(auth.error||auth.data!==true)throw Error('Acceso no autorizado');
 const start=performance.now();
 const results=await Promise.allSettled([db.from('matches').select('id').limit(1),db.functions.invoke('futgal-sync',{body:{action:'health'}})]);
 if(!active)return;
 const database=results[0].status==='fulfilled'&&!results[0].value.error;
 const sync=results[1].status==='fulfilled'&&!results[1].value.error&&typeof results[1].value.data?.active==='boolean'?results[1].value.data:null;
 S({database,sync,elapsed:Math.round(performance.now()-start),checked:new Date()});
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
 const last=state?.sync?.lastSuccess;const age=last?(Date.now()-Date.parse(last))/3600000:null;
 return <section className="sports-report"><h2>Salud de la aplicación</h2><p>Diagnóstico de solo lectura. No inicia sincronizaciones ni modifica datos.</p><button disabled={busy} onClick={()=>R(n=>n+1)}>Actualizar diagnóstico</button>{busy&&<p role="status">Comprobando servicios…</p>}{state?.denied&&<p role="alert">No se pudo verificar el acceso administrativo.</p>}{state&&!state.denied&&<><section className="metrics"><article><small>Consulta de partidos</small><strong>{state.database?'Operativa':'No disponible'}</strong></article><article><small>Servicio Futgal</small><strong>{!state.sync?'No disponible':state.sync.active?'En curso':'Sin ejecución activa'}</strong></article><article><small>Último éxito informado</small><strong>{age===null||!Number.isFinite(age)?'Sin información':age>48?'Revisar':'Reciente'}</strong></article></section><p>Última sincronización correcta informada: {last?new Date(last).toLocaleString('es-ES'):'Sin información'}</p><p>Tiempo de comprobación conjunta: {state.elapsed} ms (no es la duración de la sincronización).</p><h3>Historial de sincronizaciones</h3><div className="admin-tabs"><button aria-pressed={competition==='league'} onClick={()=>C('league')}>Liga</button><button aria-pressed={competition==='cup'} onClick={()=>C('cup')}>Copa</button></div><section className="metrics"><article><small>Ejecuciones consultadas</small><strong>{history.length}</strong></article><article><small>Fallidas</small><strong>{failures}</strong></article><article><small>Duración media de éxitos</small><strong>{duration(average)}</strong></article></section>{!history.length?<p>Historial no disponible.</p>:<div className="table"><table><thead><tr><th>Inicio</th><th>Estado</th><th>Duración aproximada</th></tr></thead><tbody>{history.map(r=><tr key={r.id}><td>{r.startedAt?new Date(r.startedAt).toLocaleString('es-ES'):'—'}</td><td>{r.status!=='completed'?'En curso o pendiente':({success:'Correcta',failure:'Error',cancelled:'Cancelada',skipped:'Omitida'}[r.conclusion]||'Otro estado')}</td><td>{duration(r.elapsedSeconds)}</td></tr>)}</tbody></table></div>}<p><small>{competition==='cup'?'Hasta 20 ejecuciones programadas de Copa; se excluyen las manuales porque no se distingue si escribieron datos.':'Hasta 20 ejecuciones de Liga con escritura solicitada.'} Entre las 30 últimas consultadas. Duración aproximada según fechas de GitHub, no tiempo exclusivo de extracción.</small></p><small>Comprobado: {state.checked.toLocaleString('es-ES')}</small></>}</section>
}
