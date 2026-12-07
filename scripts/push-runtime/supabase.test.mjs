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

const now=new Date('2027-01-08T10:00:00Z');
const fixture={id:'match',kickoff:'2027-01-10T10:00:00Z'};
test('discovery scoped to Dorneda and 48 hours',async()=>{
 const a=createSupabaseAdapter({key:'fake',fetchImpl:async(url,o)=>{
 const q=new URL(url).searchParams;
 assert.equal(q.get('or'),'(home_team_id.eq.3990553,away_team_id.eq.3990553)');
 assert.deepEqual(q.getAll('kickoff'),['gt.2027-01-08T10:00:00.000Z','lte.2027-01-10T10:00:00.000Z']);
 assert.equal(q.get('limit'),'11');assert.equal(o.method,'GET');assert.equal(o.redirect,'error');
 return Response.json([fixture,fixture]);
 }});
 assert.deepEqual(await a.upcomingMatches(now),['match']);
});
test('no upcoming fixtures',async()=>{
 const a=createSupabaseAdapter({key:'fake',fetchImpl:async()=>Response.json([])});
 assert.deepEqual(await a.upcomingMatches(now),[]);
});
for(const rows of [Array(11).fill(fixture),[{...fixture,kickoff:now.toISOString()}],[{...fixture,kickoff:'2027-01-10T10:00:01Z'}],[{...fixture,id:null}]]){
 test('reject malformed or excessive fixture batch',async()=>{
 const a=createSupabaseAdapter({key:'fake',fetchImpl:async()=>Response.json(rows)});
 await assert.rejects(a.upcomingMatches(now),/Invalid fixture batch/);
 });
}
