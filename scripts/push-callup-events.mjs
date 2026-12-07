// Snapshot must come from trusted server data. Persist notified player identities
// across reopen/close cycles; sender must recheck current closed state and selection.
export function detectCallupEvents(previous,current,now=new Date()){
 if(!current||typeof current.id!=='string'||!current.id||!Array.isArray(current.players)||current.players.length>200||current.players.some(p=>typeof p!=='string'||!p))throw Error('Invalid callup');
 const players=[...new Set(current.players)];
 const seen=new Set(previous?.publishedPlayers||[]);
 const events=[];
 const future=Date.parse(current.kickoff)>now.getTime();
 if(current.closed===true&&future){
  for(const player of players){
   if(previous&&!seen.has(player))events.push({matchId:current.id,category:'callup',revision:player});
   seen.add(player);
  }
 }
 return {events,publishedPlayers:[...seen]};
}
