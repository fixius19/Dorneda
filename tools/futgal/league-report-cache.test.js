const test=require('node:test');
const assert=require('node:assert/strict');
const {leagueReportFresh:f}=require('./league-report-cache');
const now=Date.parse('2026-12-04T08:00:00Z');
const check=(round,hours,force=false,patch={})=>f({ok:true,schemaVersion:2,acta:{local:'A',visitante:'B',temporada:'2026-2027',jornada:round},validacion:{correcto:true},fetchedAt:new Date(now-hours*3600000).toISOString(),...patch},round,12,{now,force});
test('legacy reports must be reviewed',()=>{for(const r of [1,9,12])assert.equal(check(r,24),false)});
test('consolidation requires fifteen verified days',()=>{
 const fetched=now-24*3600000;
 for(const days of [14,15,16])assert.equal(check(8,24,false,{stableSince:new Date(fetched-days*86400000).toISOString()}),days>=15);
});
test('consolidated historical reports do not expire',()=>assert.equal(check(1,720,false,{stableSince:new Date(now-45*86400000).toISOString()}),true));
test('weekly or manual force bypasses all caches',()=>{assert.equal(check(1,1,true),false);assert.equal(check(12,1,true),false)});
test('invalid cache is never reused',()=>{assert.equal(check(1,1,false,{ok:false}),false);assert.equal(check(1,1,false,{schemaVersion:1}),false);assert.equal(check(1,-1),false)});

test('forced refresh reuses only validated reports fetched during this run',()=>{
 const start=now-60000;
 const entry={ok:true,schemaVersion:2,acta:{local:'A',visitante:'B',temporada:'2026-2027',jornada:1},validacion:{correcto:true},fetchedAt:new Date(start).toISOString()};
 const fresh=(patch={},cutoff=start)=>f({...entry,...patch},1,12,{now,force:true,refreshStartedAt:cutoff});
 assert.equal(fresh(),true);
 assert.equal(fresh({fetchedAt:new Date(start-1).toISOString()}),false);
 assert.equal(fresh({fetchedAt:new Date(now+1).toISOString()}),false);
 assert.equal(fresh({validacion:{correcto:false}}),false);
 assert.equal(fresh({},NaN),false);
 assert.equal(fresh({},0),false);
 assert.equal(fresh({},now+1),false);
 assert.equal(fresh({fetchedAt:'invalid'}),false);
});

test('newly fetched report is usable during the current ordinary run',()=>{
 const start=now-60000;
 const entry={ok:true,schemaVersion:2,acta:{local:'A',visitante:'B',temporada:'2026-2027',jornada:1},validacion:{correcto:true},fetchedAt:new Date(start).toISOString()};
 assert.equal(f(entry,1,12,{now,refreshStartedAt:start}),true);
 assert.equal(f(entry,1,12,{now,refreshStartedAt:start+1}),false);
});
