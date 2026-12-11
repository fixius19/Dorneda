// Network-only navigation and API requests; cache only immutable Vite assets.
const assetCache='dorneda-static-v1';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil((async()=>{for(const key of await caches.keys())if(key.startsWith('dorneda-static-')&&key!==assetCache)await caches.delete(key);await self.clients.claim()})()));
self.addEventListener('fetch',event=>{
 const r=event.request;
 const url=new URL(r.url),scope=new URL(self.registration.scope);
 if(r.method==='GET'&&url.origin===scope.origin&&url.pathname.startsWith(scope.pathname+'assets/')&&/[-][A-Za-z0-9_-]{8,}\.(?:js|css|woff2)$/.test(url.pathname)&&!url.search&&!r.headers.has('authorization')){
  event.respondWith((async()=>{let cache;try{cache=await caches.open(assetCache);const hit=await cache.match(r);if(hit)return hit}catch{}const response=await fetch(r);if(cache&&response.ok&&response.type==='basic'&&!response.redirected&&/^(?:text\/css|(?:application|text)\/javascript|font\/woff2)/i.test(response.headers.get('content-type')||'')){try{await cache.put(r,response.clone());const keys=await cache.keys();for(const key of keys.slice(0,Math.max(0,keys.length-60)))await cache.delete(key)}catch{}}return response})());return;
 }
 if(r.mode!=='navigate'||!r.url.startsWith(self.registration.scope))return;
 event.respondWith(fetch(r).catch(()=>new Response('<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Dorneda sin conexión</title><body style="font:18px system-ui;padding:24px"><h1>Dorneda</h1><p>No hay conexión. Conéctate a internet y vuelve a abrir la aplicación.</p></body></html>',{headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'}})));
});

// Generic notification content: no private player or staff data on lock screens.
const allowedBodies=new Set(['Ya está publicado el horario de un partido.','Hay cambios en el horario o campo de un partido.','Se acerca el próximo partido del Dorneda.','Ya está disponible el resultado de un partido.','Hay novedades en tu convocatoria. Consulta la aplicación.']);
self.addEventListener('push',event=>{
 let body='Tienes novedades. Abre la aplicación para consultarlas.';
 try{const data=event.data?.json();if(allowedBodies.has(data?.body))body=data.body}catch{}
 event.waitUntil(self.registration.showNotification('Dorneda',{body,icon:new URL('icon-192.png',self.registration.scope).href,tag:'dorneda-'+body}));
});
self.addEventListener('notificationclick',event=>{event.notification.close();event.waitUntil((async()=>{const scope=self.registration.scope;const windows=await self.clients.matchAll({type:'window',includeUncontrolled:true});const existing=windows.find(c=>c.url.startsWith(scope));if(existing)return existing.focus();return self.clients.openWindow(scope)})())});
