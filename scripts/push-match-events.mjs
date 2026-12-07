// Pure detection; persistence and delivery are separate.
export function detectMatchEvents(previous,current,now=new Date()){
 if(!current||typeof current.id!=='string'||!current.id)throw Error('Invalid match');
 const time=now.getTime(),kickoff=Date.parse(current.kickoff);
 if(!Number.isFinite(time))throw Error('Invalid clock');
 const future=Number.isFinite(kickoff)&&kickoff>time;
 const scheduled=['scheduled','programado'].includes(String(current.status).toLowerCase());
 const dated=future&&scheduled&&!!current.source_time;
 const events=[];
 const add=(category,revision)=>events.push({matchId:current.id,category,revision:JSON.stringify(revision)});
 if(previous){
  const wasDated=!!previous.kickoff&&!!previous.source_time;
  if(dated&&!wasDated)add('fixture',[current.kickoff,current.venue]);
  else if(dated&&wasDated&&(previous.kickoff!==current.kickoff||previous.venue!==current.venue))add('fixture_change',[current.kickoff,current.venue]);
  const final=['finalizado','finished'].includes(String(current.status).toLowerCase());
  const wasFinal=['finalizado','finished'].includes(String(previous.status).toLowerCase());
  if(final&&!wasFinal&&Number.isInteger(current.home_score)&&Number.isInteger(current.away_score)&&Number.isFinite(kickoff)&&kickoff<=time&&kickoff>=time-48*3600000)add('result',[current.home_score,current.away_score]);
  if(dated&&kickoff-time<=2*3600000)add('upcoming',[current.kickoff]);
 }
 return events;
}
