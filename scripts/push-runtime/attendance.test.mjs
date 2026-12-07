import test from 'node:test';
import assert from 'node:assert/strict';
import {runAttendance} from './attendance.mjs';
const row={id:'device',role:'player',endpoint:'https://fcm.googleapis.com/test'};
test('default dry run never claims or sends',async()=>{
 const result=await runAttendance({matchId:'m',rpc:async(name)=>{assert.equal(name,'push_attendance_candidates');return [row]}});
 assert.equal(result.eligible,1);
});
test('rejected claim never sends',async()=>{
 const result=await runAttendance({matchId:'m',enabled:true,clock:()=>new Date('2026-12-07T12:00:00Z'),rpc:async(name)=>name==='push_attendance_candidates'?[row]:false,transport:async()=>{throw Error('Unexpected transport')}});
 assert.deepEqual(result,{sent:0,skipped:1,failed:0,expired:0});
});
test('oversized batch fails closed',async()=>{
 await assert.rejects(runAttendance({matchId:'m',rpc:async()=>Array(201).fill(row)}),/Invalid recipient batch/);
});
