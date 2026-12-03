export function officialKickoff(date,time){
 const d=/^(\d{2})-(\d{2})-(\d{4})$/.exec(date||''),t=/^(\d{1,2}):(\d{2})$/.exec(time||'');
 if(!d||!t)return null;
 const [day,month,year,hour,minute]=[d[1],d[2],d[3],t[1],t[2]].map(Number);
 if(hour>23||minute>59)return null;
 const wall=Date.UTC(year,month-1,day,hour,minute);
 const fmt=new Intl.DateTimeFormat('en-GB',{timeZone:'Europe/Madrid',year:'numeric',month:'2-digit',day:'2-digit',hour:'2-digit',minute:'2-digit',hourCycle:'h23'});
 for(const offset of [1,2]){const instant=new Date(wall-offset*3600000),p=Object.fromEntries(fmt.formatToParts(instant).map(x=>[x.type,x.value]));if(+p.year===year&&+p.month===month&&+p.day===day&&+p.hour===hour&&+p.minute===minute)return instant.toISOString()}
 return null;
}
