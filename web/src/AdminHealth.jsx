import React,{useEffect,useState} from 'react';
export default function AdminHealth({db}){
 const [state,S]=useState(null),[busy,B]=useState(true),[revision,R]=useState(0);
 useEffect(()=>{let active=true;B(true);S(null);async function load(){
 try{
 const auth=await db.rpc('is_dorneda_admin');
 if(auth.error||auth.data!==true)throw Error('Acceso no autorizado');
 const start=performance.now();
 const results=await Promise.allSettled([db.from('matches').select('id').limit(1),db.functions.invoke('futgal-sync',{body:{action:'status'}})]);
 if(!active)return;
 const database=results[0].status==='fulfilled'&&!results[0].value.error;
 const sync=results[1].status==='fulfilled'&&!results[1].value.error&&typeof results[1].value.data?.active==='boolean'?results[1].value.data:null;
 S({database,sync,elapsed:Math.round(performance.now()-start),checked:new Date()});
 }catch{if(active)S({denied:true})}finally{if(active)B(false)}
 }load();return()=>{active=false}},[db,revision]);
 const last=state?.sync?.lastSuccess;const age=last?(Date.now()-Date.parse(last))/3600000:null;
 return <section className="sports-report"><h2>Salud de la aplicación</h2><p>Diagnóstico de solo lectura. No inicia sincronizaciones ni modifica datos.</p><button disabled={busy} onClick={()=>R(n=>n+1)}>Actualizar diagnóstico</button>{busy&&<p role="status">Comprobando servicios…</p>}{state?.denied&&<p role="alert">No se pudo verificar el acceso administrativo.</p>}{state&&!state.denied&&<><section className="metrics"><article><small>Consulta de partidos</small><strong>{state.database?'Operativa':'No disponible'}</strong></article><article><small>Servicio Futgal</small><strong>{!state.sync?'No disponible':state.sync.active?'En curso':'Sin ejecución activa'}</strong></article><article><small>Último éxito informado</small><strong>{age===null||!Number.isFinite(age)?'Sin información':age>48?'Revisar':'Reciente'}</strong></article></section><p>Última sincronización correcta informada: {last?new Date(last).toLocaleString('es-ES'):'Sin información'}</p><p>Tiempo de comprobación conjunta: {state.elapsed} ms (no es la duración de la sincronización).</p><small>Comprobado: {state.checked.toLocaleString('es-ES')}</small></>}</section>
}
