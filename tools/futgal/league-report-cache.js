'use strict';
function leagueReportFresh(entry,round,latest,{now=Date.now(),force=false,refreshStartedAt}={}){
 if(!entry||entry.ok!==true||entry.schemaVersion!==2||!entry.acta?.local||!entry.acta?.visitante||!entry.acta?.temporada||entry.acta.jornada!==round||entry.validacion?.correcto!==true)return false;
 const fetchedAt=Date.parse(entry.fetchedAt);
 if(force&&(!Number.isFinite(refreshStartedAt)||refreshStartedAt<=0||refreshStartedAt>now||fetchedAt<refreshStartedAt))return false;
 const age=now-fetchedAt;
 if(!Number.isFinite(age)||age<0)return false;
 if(Number.isFinite(refreshStartedAt)&&refreshStartedAt>0&&refreshStartedAt<=now&&fetchedAt>=refreshStartedAt)return true;
 const stableSince=Date.parse(entry.stableSince);
 return !force&&Number.isFinite(stableSince)&&stableSince<=fetchedAt&&fetchedAt-stableSince>=15*86400000;
}
module.exports={leagueReportFresh};
