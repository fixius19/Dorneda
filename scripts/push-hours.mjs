const formatter=new Intl.DateTimeFormat('en-GB',{timeZone:'Europe/Madrid',hour:'2-digit',hourCycle:'h23'});
export function withinPushHours(now=new Date()){
 if(!Number.isFinite(now.getTime()))return false;
 const hour=Number(formatter.format(now));
 return hour>=8&&hour<23;
}
