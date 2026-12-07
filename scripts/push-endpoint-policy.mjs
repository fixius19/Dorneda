// Pure policy helpers; no network calls or secrets.
const origins=new Set(['https://fcm.googleapis.com','https://updates.push.services.mozilla.com','https://web.push.apple.com']);
export function allowedPushEndpoint(value){
 if(typeof value!=='string'||value.length>2048||/[\s\\]/u.test(value))return false;
 try{const u=new URL(value);return origins.has(u.origin)&&!u.username&&!u.password&&!u.hash&&!u.search&&u.pathname.length>1&&u.href===value}catch{return false}
}
export function allowedPushRecipient(role,category){
 const member=['player','staff','admin','club_friend','viewer'].includes(role);
 if(!member)return false;
 if(['fixture','fixture_change','upcoming','result'].includes(category))return true;
 if(category==='callup'||category==='attendance')return role==='player';
 if(category==='staff')return role==='staff'||role==='admin';
 return category==='sync'&&role==='admin';
}
// Role checks are necessary but not sufficient: sender must verify current
// membership, player linkage, event ownership and opt-in from trusted data.
// Transport must reject redirects; never send arbitrary user-provided URLs.
