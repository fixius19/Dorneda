import test from 'node:test';
import assert from 'node:assert/strict';
import {withinPushHours} from './push-hours.mjs';
for(const [date,expected] of [['2026-12-07T06:59:59Z',false],['2026-12-07T07:00:00Z',true],['2026-12-07T21:59:59Z',true],['2026-12-07T22:00:00Z',false],['2026-07-07T05:59:59Z',false],['2026-07-07T06:00:00Z',true],['2026-07-07T21:00:00Z',false]])test(date,()=>assert.equal(withinPushHours(new Date(date)),expected));
