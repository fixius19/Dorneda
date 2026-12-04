import test from 'node:test';
import assert from 'node:assert/strict';
import {createSupabaseAdapter} from './supabase.mjs';
test('restricted RPC',async()=>{
 const a=createSupabaseAdapter({key:'sb_secret_fake',fetchImpl:async(url,o)=>{
 assert.equal(url,'https://vychztxbjsuimpoctlxi.supabase.co/rest/v1/rpc/push_attendance_candidates');
 assert.equal(o.redirect,'error');assert.equal(o.headers.apikey,'sb_secret_fake');assert.equal(o.headers.Authorization,undefined);
 return new Response('[]');
 }});
 assert.deepEqual(await a.rpc('push_attendance_candidates',{p_match:'m'}),[]);
 assert.throws(()=>a.rpc('other',{}),/not allowed/);
});
test('errors do not expose response or credentials',async()=>{
 const a=createSupabaseAdapter({key:'fake',fetchImpl:async()=>new Response('private data',{status:403})});
 await assert.rejects(a.rpc('claim_attendance_push',{}),{message:'Database request rejected'});
});
