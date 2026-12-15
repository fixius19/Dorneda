import test from 'node:test';
import assert from 'node:assert/strict';
import {hasRecentSuccessfulSync, RECENT_SUCCESS_WINDOW_MS} from './schedule-freshness.mjs';

const now = Date.parse('2026-12-15T12:00:00.000Z');

test('skips a recovery run after a recent successful sync', () => {
  assert.equal(hasRecentSuccessfulSync([{status:'success',started_at:new Date(now-30*60*1000).toISOString()}], now), true);
});

test('does not skip after a failed sync', () => {
  assert.equal(hasRecentSuccessfulSync([{status:'failed',started_at:new Date(now-5*60*1000).toISOString()}], now), false);
});

test('does not skip when the last success is outside the recovery window', () => {
  assert.equal(hasRecentSuccessfulSync([{status:'success',started_at:new Date(now-RECENT_SUCCESS_WINDOW_MS-1).toISOString()}], now), false);
});

test('ignores malformed timestamps', () => {
  assert.equal(hasRecentSuccessfulSync([{status:'success',started_at:'not-a-date'}], now), false);
});

test('allows a small clock skew but ignores implausibly future timestamps', () => {
  assert.equal(hasRecentSuccessfulSync([{status:'success',started_at:new Date(now+4*60*1000).toISOString()}], now), true);
  assert.equal(hasRecentSuccessfulSync([{status:'success',started_at:new Date(now+6*60*1000).toISOString()}], now), false);
});
