'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {canReuseReport}=require('./cup-round-window');
const fixture={report:'https://www.futgal.es/pnfg/NPcd/NFG_CmpPartido?CodActa=123',home:{id:'1'},away:{id:'2'},dateTime:['05-09-2026'],scores:[2,1],status:'Finalizado'};
const base={round:1,activeRound:3,fixture,now:Date.parse('2026-12-06T00:00:00Z'),cached:{fixture,stableSince:'2026-11-20T00:00:00Z',fetchedAt:'2026-12-05T00:00:00Z',acta:{resultado:{local:2,visitante:1}}}};
test('reuse historical completed report',()=>assert.equal(canReuseReport(base),true));
test('reuse preceding round and older current round',()=>{for(const round of [2,3])assert.equal(canReuseReport({...base,round}),true)});
test('force full refresh',()=>assert.equal(canReuseReport({...base,force:true}),false));
test('missing checkpoint',()=>assert.equal(canReuseReport({...base,cached:null}),false));
test('changed score, date or report',()=>{for(const patch of [{scores:[3,1]},{dateTime:['06-09-2026']},{report:'other'}])assert.equal(canReuseReport({...base,fixture:{...fixture,...patch}}),false)});
test('pending or suspended fixture',()=>{for(const patch of [{scores:[]},{status:'Suspendido'},{status:'Aplazado'}])assert.equal(canReuseReport({...base,fixture:{...fixture,...patch}}),false)});

test('expired, missing or future cache timestamps force refresh',()=>{for(const fetchedAt of [undefined,'2026-12-07T00:00:00Z'])assert.equal(canReuseReport({...base,cached:{...base.cached,fetchedAt}}),false)});

test('inconsistent historical stability forces refresh',()=>assert.equal(canReuseReport({...base,cached:{...base.cached,fetchedAt:'2026-09-06T00:00:00Z'}}),false));
test('current round with insufficient stability forces refresh',()=>assert.equal(canReuseReport({...base,round:3,cached:{...base.cached,fetchedAt:'2026-11-29T00:00:00Z'}}),false));
test('recent current round reuses validated report',()=>{const f={...fixture,dateTime:['04-12-2026']};assert.equal(canReuseReport({...base,round:3,fixture:f,cached:{...base.cached,fixture:f}}),true)});
test('changed kickoff time refreshes',()=>assert.equal(canReuseReport({...base,fixture:{...fixture,dateTime:['05-09-2026','16:00']}}),false));

test('legacy cache without stability must be reviewed',()=>assert.equal(canReuseReport({...base,cached:{...base.cached,stableSince:undefined}}),false));
test('fourteen stable days are insufficient',()=>assert.equal(canReuseReport({...base,cached:{...base.cached,stableSince:'2026-11-21T00:00:00Z'}}),false));
test('consolidated report does not expire',()=>assert.equal(canReuseReport({...base,now:Date.parse('2027-05-01T00:00:00Z')}),true));
