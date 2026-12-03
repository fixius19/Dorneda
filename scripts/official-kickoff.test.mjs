import {test} from 'node:test';import assert from 'node:assert/strict';import {officialKickoff} from './official-kickoff.mjs';
test('official winter fixture',()=>assert.equal(officialKickoff('05-12-2026','16:00'),'2026-12-05T15:00:00.000Z'));
test('summer fixture',()=>assert.equal(officialKickoff('05-09-2026','16:00'),'2026-09-05T14:00:00.000Z'));
test('missing or invalid time',()=>{assert.equal(officialKickoff('05-12-2026',null),null);assert.equal(officialKickoff('31-02-2026','16:00'),null);assert.equal(officialKickoff('05-12-2026','25:00'),null)});
