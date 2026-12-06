'use strict';
function canReuseReport({round,activeRound,fixture,cached,force=false,now=Date.now()}){
 if(force||!Number.isInteger(round)||!Number.isInteger(activeRound)||round<1||activeRound>6||round>=activeRound-1)return false;
 if(!fixture?.report||!cached?.fixture||!cached?.acta)return false;
 const age=now-Date.parse(cached.fetchedAt);
 if(!Number.isFinite(age)||age<0||age>=7*86400000)return false;
 const old=cached.fixture;
 if(old.report!==fixture.report||old.home?.id!==fixture.home?.id||old.away?.id!==fixture.away?.id||old.dateTime?.[0]!==fixture.dateTime?.[0])return false;
 if(/suspend|aplaz|pendiente/i.test(fixture.status||''))return false;
 const scores=fixture.scores;
 return Array.isArray(scores)&&scores.length===2&&scores.every(x=>Number.isInteger(x)&&x>=0)&&cached.acta.resultado?.local===scores[0]&&cached.acta.resultado?.visitante===scores[1];
}
module.exports={canReuseReport};
