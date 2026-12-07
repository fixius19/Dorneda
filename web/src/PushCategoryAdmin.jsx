import './push-preferences.css';
import React,{useEffect,useState} from 'react';
const categories=[['fixture','Publicación de horario'],['fixture_change','Cambios de horario o campo'],['upcoming','Recordatorio antes del partido'],['result','Resultado final'],['callup','Publicación de convocatoria']];
export default function PushCategoryAdmin({db,role}){
 const [rows,setRows]=useState(null),[busy,setBusy]=useState(false),[message,setMessage]=useState('');
 useEffect(()=>{let active=true;setRows(null);setMessage('');if(role!=='admin')return; (async()=>{try{const r=await db.from('push_match_category_controls').select('category,enabled');if(r.error||r.data?.length!==5)throw Error();if(active)setRows(r.data)}catch{if(active)setMessage('No se pudo cargar la configuración.')}})();return()=>{active=false}},[db,role]);
 async function toggle(category,enabled){
  if(role!=='admin'||busy||!rows)return;
  setBusy(true);setMessage('');
  try{const r=await db.from('push_match_category_controls').update({enabled}).eq('category',category).select('category,enabled').single();if(r.error||r.data?.category!==category||r.data.enabled!==enabled)throw Error();setRows(old=>old.map(x=>x.category===category?r.data:x));setMessage('Cambio confirmado.')}
  catch{setRows(null);setMessage('No se pudo confirmar el cambio. Vuelve a abrir el panel.')}finally{setBusy(false)}
 }
 if(role!=='admin')return null;
 return <section aria-label="Centro de notificaciones"><h3>Centro de notificaciones</h3><p>Control global de avisos. No modifica los consentimientos individuales.</p>{categories.map(([category,label])=><label key={category} style={{display:'flex',justifyContent:'space-between',alignItems:'center',gap:12,padding:'12px 0',borderBottom:'1px solid currentColor'}}><span>{label}</span><input type="checkbox" role="switch" className="push-switch" checked={rows?.find(x=>x.category===category)?.enabled===true} disabled={busy||!rows} onChange={e=>toggle(category,e.target.checked)}/></label>)}{message&&<p role="status">{message}</p>}</section>
}
