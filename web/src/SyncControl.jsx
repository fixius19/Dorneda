import React,{useEffect,useRef,useState} from 'react';

export default function SyncControl({db,onRefresh}){
 const [busy,B]=useState(false);
 const [active,A]=useState(false);
 const [last,L]=useState(null);
 const [msg,M]=useState('');
 const [known,K]=useState(false);
 const mounted=useRef(false);
 const dispatching=useRef(false);
 const pending=useRef(false);
 const previous=useRef({last:null,active:false});
 const refresh=useRef(onRefresh);
 refresh.current=onRefresh;

 async function status(request_id){
  if(pending.current||dispatching.current)return null;
  pending.current=true;
  try{
   const r=await db.functions.invoke('futgal-sync',{body:{action:'status',...(request_id?{request_id}:{scope:'quick'})}});
   if(r.error||!r.data)throw Error('status');
   if(mounted.current&&!request_id){
    const latest=r.data.lastSuccess||null;
    A(!!r.data.active);L(latest);K(true);
    if((previous.current.active&&!r.data.active)||(previous.current.last&&latest&&previous.current.last!==latest))refresh.current?.();
    previous.current={last:latest,active:!!r.data.active};
   }
   return r.data;
  }catch{
   if(mounted.current&&!request_id){K(false);M('No se pudo consultar el estado de GitHub Actions.');}
   return null;
  }finally{pending.current=false;}
 }

 useEffect(()=>{
  mounted.current=true;
  status();
  const timer=setInterval(()=>{if(!document.hidden)status()},30000);
  const onVisibility=()=>{if(!document.hidden)status()};
  document.addEventListener('visibilitychange',onVisibility);
  return()=>{mounted.current=false;clearInterval(timer);document.removeEventListener('visibilitychange',onVisibility)};
 },[db]);

 async function run(){
  if(dispatching.current||pending.current||!known||active||!confirm('¿Actualizar únicamente la jornada en curso?'))return;
  dispatching.current=true;
  B(true);A(true);M('Solicitando actualización de jornada…');
  const requestId=Date.now()+'-'+Math.random().toString(36).slice(2,10);
  let submitted=false,finished=false;
  try{
   const dispatch=await db.functions.invoke('futgal-sync',{body:{action:'dispatch',request_id:requestId}});
   if(dispatch.error||!dispatch.data?.requested)throw Error(dispatch.data?.error||'No se pudo solicitar la actualización.');
   submitted=true;
   M('Actualizando jornada…');
   let found=false,waitingSince=Date.now();
   while(mounted.current){
    await new Promise(resolve=>setTimeout(resolve,4000));
    const state=await db.functions.invoke('futgal-sync',{body:{action:'status',request_id:requestId}});
    if(state.error||!state.data)continue;
    if(!state.data.found){if(Date.now()-waitingSince>30000)M('Solicitud enviada; esperando a que GitHub Actions inicie la ejecución…');continue;}
    found=true;
    if(state.data.active)continue;
    A(false);finished=true;
    if(state.data.conclusion==='success'){
     L(state.data.lastSuccess||new Date().toISOString());
     M('Jornada actualizada correctamente.');
     refresh.current?.();
     return;
    }
    throw Error('La actualización terminó con estado '+(state.data.conclusion||state.data.status||'desconocido')+'.');
   }
   if(!mounted.current)return;
   if(!found)throw Error('GitHub Actions no confirmó la ejecución. Comprueba el estado antes de volver a solicitarla.');
  }catch(e){
   M(e.message||'No se pudo completar la actualización.');
   if(!submitted||finished){A(false);K(true)}else{A(true);K(false)}
  }finally{
   dispatching.current=false;
   if(mounted.current){B(false);if(!known)status();}
  }
 }

 return <span className="sync-control" style={{display:'inline-flex',alignItems:'center',gap:8}}>
  <button type="button" disabled={busy||active||!known} title={last?'Última actualización: '+new Date(last).toLocaleString('es-ES'):'Actualizar jornada'} aria-label={busy||active?'Actualizando jornada':'Actualizar jornada'} onClick={run}>
   {busy||active?<span className="sync-spinner" aria-hidden="true"/>:'↻'}
  </button>
  {active&&!busy&&<small role="status">Actualización de jornada en curso…</small>}
  {msg&&<small role={known?'status':'alert'}>{msg}</small>}
  {known&&last&&!active&&Date.now()-Date.parse(last)>48*3600000&&<small role="status">Aviso: última actualización correcta hace más de 48 horas.</small>}
 </span>;
}
