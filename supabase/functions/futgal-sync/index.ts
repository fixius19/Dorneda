import {createClient} from 'https://esm.sh/@supabase/supabase-js@2';
const cors={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS'};
const reply=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{...cors,'Content-Type':'application/json'}});
Deno.serve(async req=>{
 if(req.method==='OPTIONS')return new Response(null,{headers:cors});
 if(req.method!=='POST')return reply({error:'Method not allowed'},405);
 const auth=req.headers.get('Authorization')||'';
 if(!auth.startsWith('Bearer '))return reply({error:'Unauthorized'},401);
 const db=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:auth}}});
 const {data:user,error}=await db.auth.getUser(auth.slice(7));
 if(error||!user.user)return reply({error:'Unauthorized'},401);
 const role=await db.rpc('is_dorneda_admin');
 if(role.error||role.data!==true)return reply({error:'Forbidden'},403);
 const token=Deno.env.get('FUTGAL_GITHUB_TOKEN');
 if(!token)return reply({error:'Sincronización manual pendiente de configuración'},503);
 const workflow='https://api.github.com/repos/fixius19/Dorneda/actions/workflows/actualizar-futgal-rapido.yml';
 const fullWorkflow='https://api.github.com/repos/fixius19/Dorneda/actions/workflows/futgal-v2-sync.yml';
 const headers={Authorization:'Bearer '+token,Accept:'application/vnd.github+json','X-GitHub-Api-Version':'2022-11-28','Content-Type':'application/json'};
 try{
  const body=await req.json();
  if(body.action==='health'){
   const healthResponse=await fetch(fullWorkflow+'/runs?branch=dorneda-v2&per_page=30',{headers,signal:AbortSignal.timeout(12000)});
   if(!healthResponse.ok)return reply({error:'No se pudo consultar GitHub'},502);
   const fullRuns=(await healthResponse.json()).workflow_runs||[];
   const fullActive=fullRuns.some((r:any)=>r.status!=='completed');
   const last=fullRuns.find((r:any)=>r.conclusion==='success'&&(r.event==='schedule'||r.event==='workflow_dispatch'&&r.display_title==='Sincronización Futgal con escritura'));
   const summarize=(items:any[])=>items.slice(0,20).map((r:any)=>{
    const start=Date.parse(r.run_started_at),end=Date.parse(r.updated_at);
    return {id:r.id,status:r.status,conclusion:r.conclusion,startedAt:r.run_started_at,finishedAt:r.status==='completed'?r.updated_at:null,elapsedSeconds:r.status==='completed'&&Number.isFinite(start)&&Number.isFinite(end)&&end>=start?Math.round((end-start)/1000):null};
   });
   const history=summarize(fullRuns.filter((r:any)=>r.event==='schedule'||r.event==='workflow_dispatch'&&r.display_title==='Sincronización Futgal con escritura'));
   let cupHistory=null;
   try{
    const cup=await fetch('https://api.github.com/repos/fixius19/Dorneda/actions/workflows/futgal-discovery.yml/runs?branch=dorneda-v2&per_page=30',{headers,signal:AbortSignal.timeout(10000)});
    if(cup.ok){const data=await cup.json();cupHistory=summarize((data.workflow_runs||[]).filter((r:any)=>r.event==='schedule'));}
   }catch{/* Preserve league diagnostics if cup is unavailable. */}
   return reply({active:fullActive,lastSuccess:last?.updated_at??null,history,cupHistory});
  }
  // Compatibilidad temporal con clientes anteriores a la actualización rápida.
  if(body.action==='status'&&!body.request_id&&body.scope!=='quick'){
   const legacy=await fetch(fullWorkflow+'/runs?branch=dorneda-v2&per_page=30',{headers,signal:AbortSignal.timeout(12000)});
   if(!legacy.ok)return reply({error:'No se pudo consultar GitHub'},502);
   const legacyRuns=(await legacy.json()).workflow_runs||[];
   const last=legacyRuns.find((r:any)=>r.conclusion==='success'&&(r.event==='schedule'||r.event==='workflow_dispatch'&&r.display_title==='Sincronización Futgal con escritura'));
   return reply({active:legacyRuns.some((r:any)=>r.status!=='completed'),lastSuccess:last?.updated_at??null});
  }
  if(body.action==='dispatch'&&!body.request_id){
   const legacy=await fetch(fullWorkflow+'/runs?branch=dorneda-v2&per_page=30',{headers,signal:AbortSignal.timeout(12000)});
   if(!legacy.ok)return reply({error:'No se pudo consultar GitHub'},502);
   const legacyRuns=(await legacy.json()).workflow_runs||[];
   if(legacyRuns.some((r:any)=>r.status!=='completed'))return reply({error:'Ya existe una sincronización en curso'},409);
   const serviceKey=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
   if(!serviceKey)return reply({error:'Sincronización pendiente de configuración'},503);
   const service=createClient(Deno.env.get('SUPABASE_URL')!,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
   const reservation=await service.rpc('reserve_futgal_dispatch');
   if(reservation.error)return reply({error:'No se pudo reservar la sincronización'},503);
   if(reservation.data!==true)return reply({error:'Ya existe una solicitud reciente'},409);
   const dispatch=await fetch(fullWorkflow+'/dispatches',{method:'POST',headers,body:JSON.stringify({ref:'dorneda-v2',inputs:{apply:true}}),signal:AbortSignal.timeout(12000)});
   return dispatch.ok?reply({requested:true}):reply({error:'GitHub rechazó la solicitud'},502);
  }
  const res=await fetch(workflow+'/runs?branch=dorneda-v2&per_page=30',{headers,signal:AbortSignal.timeout(12000)});
  if(!res.ok)return reply({error:'No se pudo consultar GitHub Actions'},502);
  const runs=(await res.json()).workflow_runs||[];
  const manual=runs.filter((r:any)=>r.event==='workflow_dispatch');
  const active=manual.filter((r:any)=>r.status!=='completed');
  const last=manual.find((r:any)=>r.conclusion==='success');
  if(body.action==='status'){
   const requestId=typeof body.request_id==='string'?body.request_id:'';
   if(requestId){
    const run=manual.find((r:any)=>String(r.display_title||r.name||'').includes(requestId));
    if(!run)return reply({found:false,active:false,lastSuccess:last?.updated_at??null});
    return reply({found:true,active:run.status!=='completed',status:run.status,conclusion:run.conclusion??null,runId:run.id,lastSuccess:last?.updated_at??null});
   }
   return reply({active:active.length>0,lastSuccess:last?.updated_at??null});
  }
  if(body.action!=='dispatch')return reply({error:'Invalid action'},400);
  const requestId=String(body.request_id||'');
  if(!/^[A-Za-z0-9-]{8,80}$/.test(requestId))return reply({error:'Identificador de solicitud no válido'},400);
  if(active.length)return reply({error:'Ya existe una actualización de jornada en curso'},409);
  const serviceKey=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if(!serviceKey)return reply({error:'Sincronización pendiente de configuración'},503);
  const service=createClient(Deno.env.get('SUPABASE_URL')!,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const reservation=await service.rpc('reserve_futgal_dispatch');
  if(reservation.error)return reply({error:'No se pudo reservar la actualización'},503);
  if(reservation.data!==true)return reply({error:'Ya existe una solicitud reciente'},409);
  const dispatch=await fetch(workflow+'/dispatches',{method:'POST',headers,body:JSON.stringify({ref:'dorneda-v2',inputs:{request_id:requestId}}),signal:AbortSignal.timeout(12000)});
  return dispatch.ok?reply({requested:true,request_id:requestId}):reply({error:'GitHub rechazó la solicitud'},502);
 }catch{return reply({error:'No se pudo conectar con GitHub'},502)}
});
