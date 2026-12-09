'use strict';
function canReuseReport({round,activeRound,fixture,cached,force=false,now=Date.now()}){
 if(force||!Number.isInteger(round)||!Number.isInteger(activeRound)||round<1||activeRound>6||round>activeRound)return false;
 if(!fixture?.report||!cached?.fixture||!cached?.acta)return false;
 const age=now-Date.parse(cached.fetchedAt);
 if(!Number.isFinite(age)||age<0)return false;
 if(round===activeRound){
  const match=/^(\d{2})-(\d{2})-(\d{4})$/.exec(fixture.dateTime?.[0]||'');
  if(!match)return false;
  const day=Date.UTC(Number(match[3]),Number(match[2])-1,Number(match[1]));
  if(new Date(day).toISOString().slice(0,10)!==`${match[3]}-${match[2]}-${match[1]}`)return false;
 }
 const old=cached.fixture;
 if(old.report!==fixture.report||old.home?.id!==fixture.home?.id||old.away?.id!==fixture.away?.id||JSON.stringify(old.dateTime)!==JSON.stringify(fixture.dateTime))return false;
 if(/suspend|aplaz|pendiente/i.test(fixture.status||''))return false;
 const scores=fixture.scores;
 const valid=Array.isArray(scores)&&scores.length===2&&scores.every(x=>Number.isInteger(x)&&x>=0)&&cached.acta.resultado?.local===scores[0]&&cached.acta.resultado?.visitante===scores[1];
 const stableSince=Date.parse(cached.stableSince);
 const fetched=Date.parse(cached.fetchedAt);
 return valid&&Number.isFinite(stableSince)&&stableSince<=fetched&&fetched-stableSince>=15*86400000;

}
module.exports={canReuseReport};
