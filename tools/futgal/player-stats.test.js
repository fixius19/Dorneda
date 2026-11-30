const {test}=require('node:test');
const assert=require('node:assert/strict');
const {extractPlayerStats}=require('./player-stats');
const {refreshStats}=require('./stats-cache');
function fixture(overrides={}){
 const groups={Partidos:{Convocados:'10',Titular:'7',Suplente:'3',Jugados:'10',...overrides},Sanciones:{Total:'0','Tarjeta amarilla':'0','Doble tarjeta amarilla':'0','Tarjeta roja':'0'},Goles:{Total:'0'}};
 return {evaluate:async fn=>{
 const previous=global.document;
 global.document={querySelectorAll:()=>Object.entries(groups).map(([title,rows])=>({querySelector:()=>({textContent:title}),querySelectorAll:()=>Object.entries(rows).map(([k,v])=>({querySelectorAll:()=>[{textContent:k},{textContent:v}]}))}))};
 try{return fn();}finally{global.document=previous;}
 }};
}
test('valid official aggregate statistics',async()=>{
 const s=await extractPlayerStats(fixture());
 assert.equal(s.called_up,10);assert.equal(s.starts,7);assert.equal(s.played,10);
});
test('reject inconsistent participation',async()=>assert.rejects(extractPlayerStats(fixture({Jugados:'11'})),/Inconsistent/));
test('reject invalid numeric field',async()=>assert.rejects(extractPlayerStats(fixture({Titular:'-1'})),/invalid statistic/));
test('reject missing field',async()=>assert.rejects(extractPlayerStats(fixture({Jugados:''})),/invalid statistic/));
test('fresh cache avoids network',async()=>{
 const t={futgal_id:'123',report_id:'456',competition_id:'league',team_id:'team',expectedHeading:'Player',expectedTeam:'Team',expectedCompetition:'League',expectedSeason:'2026'};
 const key=JSON.stringify(['123','league','team']);
 const now=Date.now();
 const result=await refreshStats({newPage(){throw Error('Unexpected network');}},[t],{[key]:{schemaVersion:1,fetched_at:new Date(now).toISOString()}},{now});
 assert.equal(result.attempted,0);
});
test('invalid batch limit rejected',async()=>assert.rejects(refreshStats({},[],{},{limit:51}),/Invalid batch/));
