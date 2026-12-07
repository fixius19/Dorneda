import test from 'node:test';
import assert from 'node:assert/strict';
import {sendPushBatch} from './push-sender.mjs';
test('disabled sender never loads data',async()=>{assert.equal((await sendPushBatch({loadEvent:()=>{throw Error()}})).sent,0)});
test('only claimed eligible recipients reach transport',async()=>{
 const base={authorized:true,optIn:true,role:'player',endpoint:'https://fcm.googleapis.com/test'};
 const calls=[],removed=[];
 const result=await sendPushBatch({enabled:true,clock:()=>new Date('2026-12-07T12:00:00Z'),eventId:'e',loadEvent:async()=>({verified:true,id:'e',revision:'1',category:'attendance',matchId:'m'}),loadRecipients:async()=>[{...base,id:'a'},{...base,id:'b'},{...base,id:'c',optIn:false},{...base,id:'d',endpoint:'https://localhost/test'},{...base,id:'e'}],claim:async x=>x.subscriptionId!=='b',transport:async(r,p)=>{calls.push(r.id);assert.deepEqual(Object.keys(p),['title','body']);return r.id==='e'?410:201},removeExpired:async id=>removed.push(id)});
 assert.deepEqual(calls,['a','e']);assert.deepEqual(removed,['e']);assert.deepEqual(result,{sent:1,skipped:3,failed:0,expired:1});
});

test('reject batches over 200 before claiming or sending',async()=>{await assert.rejects(sendPushBatch({enabled:true,clock:()=>new Date('2026-12-07T12:00:00Z'),eventId:'e',loadEvent:async()=>({verified:true,id:'e',revision:'1',category:'fixture'}),loadRecipients:async()=>Array(201).fill(null),claim:()=>assert.fail('unexpected claim'),transport:()=>assert.fail('unexpected transport')}),/Invalid recipient batch/);const r=await sendPushBatch({enabled:true,clock:()=>new Date('2026-12-07T12:00:00Z'),eventId:'e',loadEvent:async()=>({verified:true,id:'e',revision:'1',category:'fixture'}),loadRecipients:async()=>Array(200).fill(null)});assert.equal(r.skipped,200)});

test('quiet hours prevent claims and transport',async()=>{const r=await sendPushBatch({enabled:true,clock:()=>new Date('2026-12-07T06:59:59Z'),loadEvent:()=>assert.fail('unexpected load')});assert.equal(r.sent,0)});
