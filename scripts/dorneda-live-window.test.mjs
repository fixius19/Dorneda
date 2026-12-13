import test from 'node:test';
import assert from 'node:assert/strict';
import {DORNEDA_LIVE_REFRESH_OFFSETS,dueDornedaLiveRefreshOffset} from './dorneda-live-window.mjs';

test('the first window makes exactly three checks at +45, +50 and +55',()=>{
 assert.deepEqual(DORNEDA_LIVE_REFRESH_OFFSETS.slice(0,3),[45,50,55]);
 for(const [minute,expected] of [[45,45],[49.9,45],[50,50],[54.9,50],[55,55],[59.9,55]]) {
  assert.equal(dueDornedaLiveRefreshOffset(minute),expected);
 }
});

test('the two-hour window makes at most six checks over 30 minutes',()=>{
 const offsets=DORNEDA_LIVE_REFRESH_OFFSETS.slice(3);
 assert.deepEqual(offsets,[120,125,130,135,140,145]);
 for(const [minute,expected] of [[120,120],[124.9,120],[125,125],[145,145],[149.9,145],[150,null]]) {
  assert.equal(dueDornedaLiveRefreshOffset(minute),expected);
 }
});

test('outside the polling windows no query is scheduled',()=>{
 for(const minute of [-1,0,44.9,60,119.9,150,180]) assert.equal(dueDornedaLiveRefreshOffset(minute),null);
});
