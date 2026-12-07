import {test} from 'node:test';
import assert from 'node:assert/strict';
import {detectMatchEvents as detect} from './push-match-events.mjs';
const now=new Date('2027-01-10T09:00:00Z');
const m={id:'m',kickoff:'2027-01-10T10:00:00Z',source_time:'11:00',venue:'A Marola',status:'PROGRAMADO'};
const cats=(a,b)=>detect(a,b,now).map(e=>e.category);
test('initial baseline silent',()=>assert.deepEqual(cats(null,m),[]));
test('new confirmed time',()=>assert.deepEqual(cats({...m,source_time:null},m),['fixture','upcoming']));
test('venue change',()=>assert.deepEqual(cats(m,{...m,venue:'Otro'}),['fixture_change','upcoming']));
test('unchanged outside reminder window',()=>{const x={...m,kickoff:'2027-01-11T10:00:00Z'};assert.deepEqual(cats(x,x),[])});
test('recent final result',()=>{const x={...m,kickoff:'2027-01-09T10:00:00Z'};assert.deepEqual(cats(x,{...x,status:'FINALIZADO',home_score:2,away_score:1}),['result'])});
test('historical result silent',()=>{const x={...m,kickoff:'2026-12-01T10:00:00Z'};assert.deepEqual(cats(x,{...x,status:'FINALIZADO',home_score:2,away_score:1}),[])});
test('unconfirmed time silent',()=>{const x={...m,source_time:null};assert.deepEqual(cats(x,x),[])});

test('four hour reminder boundary is inclusive',()=>{
 const x={...m,kickoff:'2027-01-10T13:00:00Z'};
 assert.deepEqual(cats(x,x),['upcoming']);
 assert.deepEqual(detect(x,x,new Date(now.getTime()-1)),[]);
});
test('reminder never fires at or after kickoff',()=>{
 assert.deepEqual(detect(m,m,new Date(m.kickoff)),[]);
 assert.deepEqual(detect(m,m,new Date(Date.parse(m.kickoff)+1)),[]);
});
