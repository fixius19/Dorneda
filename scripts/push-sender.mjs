import {withinPushHours} from './push-hours.mjs';
import {createHash} from 'node:crypto';
import {allowedPushEndpoint,allowedPushRecipient} from './push-endpoint-policy.mjs';
// Internal orchestration only. No public endpoint or production transport.
// Adapter must load current trusted event/recipient data, reject redirects,
// and use a standard Web Push library. No identifying data in output.
export async function sendPushBatch({enabled=false,eventId,loadEvent,loadRecipients,claim,transport,removeExpired,clock=()=>new Date()}){
 const result={sent:0,skipped:0,failed:0,expired:0};
 if(enabled!==true||!withinPushHours(clock()))return result;
 const event=await loadEvent(eventId);
 if(!event||event.verified!==true||typeof event.id!=='string'||typeof event.revision!=='string')return result;
 const category=event.category;
 const eventKey=createHash('sha256').update(JSON.stringify([category,event.id,event.revision])).digest('hex');
 const recipients=await loadRecipients(event);
 if(!Array.isArray(recipients)||recipients.length>200)throw Error('Invalid recipient batch');
 for(const r of recipients){
  if(!withinPushHours(clock()))break;
  if(!r||r.authorized!==true||r.optIn!==true||!allowedPushRecipient(r.role,category)||!allowedPushEndpoint(r.endpoint)||typeof r.id!=='string'||!r.id){result.skipped++;continue}
  try{
   if(await claim({subscriptionId:r.id,eventKey,category,matchId:event.matchId??null})!==true){result.skipped++;continue}
   const messages={fixture:'Ya está publicado el horario de un partido.',fixture_change:'Hay cambios en el horario o campo de un partido.',upcoming:'Se acerca el próximo partido del Dorneda.',result:'Ya está disponible el resultado de un partido.',callup:'Hay novedades en tu convocatoria. Consulta la aplicación.'};
   const status=await transport(r,{title:'Dorneda',body:messages[category]||'Tienes novedades. Abre la aplicación para consultarlas.'});
   if(status===404||status===410){await removeExpired(r.id,r.endpoint);result.expired++}
   else if(Number.isInteger(status)&&status>=200&&status<300)result.sent++;
   else result.failed++;
  }catch{result.failed++}
 }
 return result;
}
