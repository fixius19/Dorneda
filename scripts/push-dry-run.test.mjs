import test from 'node:test';
import assert from 'node:assert/strict';
import {simulatePush} from './push-dry-run.mjs';
test('simulation aggregates without exposing endpoints',()=>{
 const r={role:'player',authorized:true,optIn:true,endpoint:'https://fcm.googleapis.com/example'};
 assert.deepEqual(simulatePush({category:'callup',recipients:[r,r,{...r,authorized:false},{...r,optIn:false},{...r,role:'staff'},{...r,endpoint:'https://localhost/example'},null]}),{eligible:1,rejected:5,duplicates:1});
});
test('unknown category fails closed',()=>assert.deepEqual(simulatePush({category:'unknown',recipients:[{role:'admin',authorized:true,optIn:true,endpoint:'https://fcm.googleapis.com/example'}]}),{eligible:0,rejected:1,duplicates:0}));
