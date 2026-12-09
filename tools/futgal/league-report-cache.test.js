const test=require('node:test');
const assert=require('node:assert/strict');
const {leagueReportFresh:f}=require('./league-report-cache');
const now=Date.parse('2026-12-04T08:00:00Z');
const check=(round,hours,force=false,patch={})=>f({ok:true,schemaVersion:2,acta:{local:'A',visitante:'B',temporada:'2026-2027',jornada:round},validacion:{correcto:true},fetchedAt:new Date(now-hours*3600000).toISOString(),...patch},round,12,{now,force});
test('recent four rounds use the same weekly audit interval',()=>{for(const r of [9,10,11,12]){assert.equal(check(r,24),true);assert.equal(check(r,167),true);assert.equal(check(r,168),false)}});
test('historical reports expire after seven days',()=>{assert.equal(check(8,167),true);assert.equal(check(8,168),false)});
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
