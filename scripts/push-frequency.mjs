// Pure policy: history must come from trusted persistent claims.
// Production sender must serialize claims and frequency checks atomically.
export function canAttemptPush({category,matchId,now,deviceHistory,accountHistory}){
 if(!['fixture','upcoming','callup','attendance','staff','sync'].includes(category)||!Number.isFinite(now)||!Array.isArray(deviceHistory)||!Array.isArray(accountHistory))return false;
 const valid=h=>h.every(x=>x&&Number.isFinite(x.at)&&x.at<=now);
 if(!valid(deviceHistory)||!valid(accountHistory))return false;
 const recent=x=>x.at>now-86400000;
 if(deviceHistory.filter(recent).length>=5)return false;
 if(category==='attendance'){
  if(typeof matchId!=='string'||!matchId)return false;
  if(accountHistory.some(x=>recent(x)&&x.category==='attendance'&&x.matchId===matchId))return false;
 }
 return true;
}
