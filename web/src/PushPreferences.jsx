import React,{useEffect,useState} from 'react';
const key=import.meta.env.VITE_PUSH_ENABLED==='true'?(import.meta.env.VITE_PUSH_VAPID_PUBLIC_KEY||''):'';
const supported=()=>window.isSecureContext&&'serviceWorker' in navigator&&'PushManager' in window&&'Notification' in window;
const decode=s=>Uint8Array.from(atob(s.replace(/-/g,'+').replace(/_/g,'/').padEnd(Math.ceil(s.length/4)*4,'=')),c=>c.charCodeAt(0));
export async function revokeDevicePush(db,user){
 if(!supported())return;
 const reg=await navigator.serviceWorker.getRegistration();
 const sub=await reg?.pushManager.getSubscription();
 if(!sub)return;
 // Invalidate browser endpoint even if the server is temporarily unreachable.
 try{await db.from('push_subscriptions').delete().eq('user_id',user).eq('endpoint',sub.endpoint)}finally{await sub.unsubscribe()}
}
function CategoryConsent({db,user,role}){
 const [rows,S]=useState(null),[busy,B]=useState(false),[error,E]=useState('');
 const categories=[...(['player','staff','admin','club_friend','viewer'].includes(role)?[['fixture','Publicación de fecha y hora'],['fixture_change','Cambios de horario o campo'],['upcoming','Recordatorio antes del partido'],['result','Resultado final']]:[]),...(role==='player'?[['callup','Publicación de convocatoria'],['attendance','Recordatorios de asistencia']]:[])];
 useEffect(()=>{let active=true;S(null);E('');(async()=>{try{const r=await db.from('push_consents').select('category').eq('user_id',user);if(r.error)throw r.error;if(active)S(r.data.map(x=>x.category))}catch{if(active)E('No se pudieron cargar los consentimientos.')}})();return()=>{active=false}},[db,user,role]);
 async function toggle(category,checked){if(busy||!rows)return;B(true);E('');try{const r=checked?await db.from('push_consents').insert({user_id:user,category}):await db.from('push_consents').delete().eq('user_id',user).eq('category',category);if(r.error)throw r.error;const fresh=await db.from('push_consents').select('category').eq('user_id',user);if(fresh.error)throw fresh.error;S(fresh.data.map(x=>x.category))}catch{S(null);E('No se pudo confirmar el cambio. Vuelve a abrir el perfil para comprobarlo.')}finally{B(false)}}
 return <div><h4>Tipos de avisos push</h4><p>Preferencias de tu cuenta, aplicables a todos tus dispositivos registrados.</p>{categories.map(([category,label])=><label key={category}><input type="checkbox" role="switch" checked={rows?.includes(category)||false} disabled={busy||rows===null} onChange={e=>toggle(category,e.target.checked)}/>{label}</label>)}{error&&<p role="alert">{error}</p>}</div>
}
export default function PushPreferences({db,session,role}){
 const [enabled,E]=useState(false),[busy,B]=useState(false),[message,M]=useState(''),[ready,R]=useState(false);
 const user=session.user.id;
 useEffect(()=>{let active=true;E(false);R(false);if(!supported()||!key)return;async function load(){try{const reg=await navigator.serviceWorker.getRegistration();const sub=await reg?.pushManager.getSubscription();if(sub){const r=await db.from('push_subscriptions').select('id').eq('user_id',user).eq('endpoint',sub.endpoint).maybeSingle();if(r.error)throw r.error;if(active)E(!!r.data)}if(active)R(!!reg)}catch{if(active)M('No se pudo consultar la suscripción.')}}load();return()=>{active=false}},[db,user]);
 async function change(){if(busy||!ready)return;B(true);M('');let created=null;try{const permission=enabled?'granted':await Notification.requestPermission();const reg=await navigator.serviceWorker.getRegistration();if(!reg)throw Error();let sub=await reg.pushManager.getSubscription();if(enabled){if(sub){const r=await db.from('push_subscriptions').delete().eq('user_id',user).eq('endpoint',sub.endpoint);if(r.error)throw r.error;await sub.unsubscribe()}E(false);M('Notificaciones desactivadas.');return}if(permission!=='granted'){M('Permiso no concedido.');return}if(sub){await sub.unsubscribe();sub=null}if(!sub){sub=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:decode(key)});created=sub}const j=sub.toJSON();const r=await db.from('push_subscriptions').insert({user_id:user,endpoint:j.endpoint,p256dh:j.keys.p256dh,auth:j.keys.auth});if(r.error)throw r.error;E(true);M('Dispositivo registrado. El envío depende de la configuración del servidor.')}catch{if(created)await created.unsubscribe().catch(()=>{});M('No se pudo completar el cambio. Revisa los permisos o contacta con administración.')}finally{B(false)}}
 return <section><h3>Notificaciones push</h3><p>Recibe avisos en este dispositivo cuando el servicio esté disponible.</p><label><input type="checkbox" role="switch" checked={enabled} disabled={busy||!ready||!key} onChange={change}/>Activar notificaciones en este dispositivo</label>{!supported()?<p>Este navegador no admite notificaciones push.</p>:!key?<p>Servicio push pendiente de configuración.</p>:null}{message&&<p role="status">{message}</p>}{key&&['player','staff','admin','club_friend','viewer'].includes(role)&&<CategoryConsent key={user+':'+role} db={db} user={user} role={role}/>}</section>
}
