// Network-only service worker: never cache authenticated responses.
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',event=>event.waitUntil(self.clients.claim()));
self.addEventListener('fetch',event=>{
 const r=event.request;
 if(r.mode!=='navigate'||!r.url.startsWith(self.registration.scope))return;
 event.respondWith(fetch(r).catch(()=>new Response('<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Dorneda sin conexión</title><body style="font:18px system-ui;padding:24px"><h1>Dorneda</h1><p>No hay conexión. Conéctate a internet y vuelve a abrir la aplicación.</p></body></html>',{headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'}})));
});
