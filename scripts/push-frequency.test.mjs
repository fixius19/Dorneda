import test from 'node:test';
import assert from 'node:assert/strict';
import {canAttemptPush} from './push-frequency.mjs';
const now=200000000;
const base={category:'attendance',matchId:'m1',now,deviceHistory:[],accountHistory:[]};
test('frequency limits',()=>{
 assert.equal(canAttemptPush(base),true);
 assert.equal(canAttemptPush({...base,deviceHistory:Array.from({length:5},()=>({at:now-1}))}),false);
 assert.equal(canAttemptPush({...base,deviceHistory:Array.from({length:4},()=>({at:now-1}))}),true);
 assert.equal(canAttemptPush({...base,accountHistory:[{at:now-1,category:'attendance',matchId:'m1'}]}),false);
 assert.equal(canAttemptPush({...base,accountHistory:[{at:now-86400000,category:'attendance',matchId:'m1'}]}),true);
 assert.equal(canAttemptPush({...base,accountHistory:[{at:now-1,category:'attendance',matchId:'m2'}]}),true);
 assert.equal(canAttemptPush({...base,deviceHistory:[{at:now+1}]}),false);
 assert.equal(canAttemptPush({...base,category:'unknown'}),false);
 assert.equal(canAttemptPush({...base,matchId:null}),false);
});
