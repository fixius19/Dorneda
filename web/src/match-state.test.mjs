import test from 'node:test';
import assert from 'node:assert/strict';
import {isLiveFixture, nextFixture, LIVE_MATCH_WINDOW_MS} from './match-state.mjs';

const now = Date.parse('2026-12-13T12:00:00Z');
const fixture = (minutesAgo, extra = {}) => ({
  id: String(minutesAgo),
  kickoff: new Date(now - minutesAgo * 60000).toISOString(),
  home_score: null,
  away_score: null,
  status: 'PROGRAMADO',
  ...extra
});

test('a scheduled match remains live from kickoff for less than two hours', () => {
  assert.equal(isLiveFixture(fixture(0), now), true);
  assert.equal(isLiveFixture(fixture(119), now), true);
  assert.equal(isLiveFixture(fixture(120), now), false);
  assert.equal(LIVE_MATCH_WINDOW_MS, 7200000);
});

test('finished and suspended matches never appear live, but an in-play score does', () => {
  assert.equal(isLiveFixture(fixture(20, {status:'FINALIZADO'}), now), false);
  assert.equal(isLiveFixture(fixture(20, {status:'SUSPENDIDO'}), now), false);
  assert.equal(isLiveFixture(fixture(20, {home_score:1,away_score:0}), now), true);
});

test('an in-progress fixture takes priority over a future fixture', () => {
  const live = fixture(35);
  const upcoming = {id:'future', kickoff:new Date(now + 3600000).toISOString(),
    source_date:'14-12-2026', source_time:'13:00', status:'PROGRAMADO',
    home_score:null, away_score:null};
  assert.equal(nextFixture([upcoming, live], now).id, live.id);
});

test('a fixture older than two hours is no longer presented as live', () => {
  const stale = fixture(121);
  assert.equal(isLiveFixture(stale, now), false);
});

test('source_date supports both FUTGAL date formats when kickoff is absent', () => {
  const ddmmyyyy = {id:'ddmmyyyy',kickoff:null,source_date:'14-12-2026',source_time:'13:00',status:'PROGRAMADO',home_score:null};
  const iso = {id:'iso',kickoff:null,source_date:'2026-12-14',source_time:'13:00',status:'PROGRAMADO',home_score:null};
  assert.equal(nextFixture([ddmmyyyy], now).id, 'ddmmyyyy');
  assert.equal(nextFixture([iso], now).id, 'iso');
});
