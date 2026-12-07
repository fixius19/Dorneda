import {test} from 'node:test';
import assert from 'node:assert/strict';
import {processMatch} from './push-match-processing.mjs';
const now=new Date('2027-01-09T10:00:00Z');
const current={id:'m',kickoff:'2027-01-10T10:00:00Z',source_time:'11:00',status:'PROGRAMADO',venue:'A',closed:true,players:['p']};
test('silent baseline persists published players',async()=>{
 const result=await processMatch({current,previous:null,now,persist:async args=>{assert.deepEqual(args.p_events,[]);assert.deepEqual(args.p_next.publishedPlayers,['p']);return true}});
 assert.deepEqual(result,{saved:true,events:0});
});
test('closure and venue change persist together',async()=>{
 const previous={...current,closed:false,venue:'B',publishedPlayers:[]};
 const result=await processMatch({current,previous,now,persist:async args=>{assert.deepEqual(args.p_events.map(e=>e.category),['fixture_change','callup']);assert.equal(args.p_events[0].expires_at,current.kickoff.replace('Z','.000Z'));return true}});
 assert.equal(result.events,2);
});
test('stale snapshot is not reported as saved',async()=>assert.deepEqual(await processMatch({current,previous:null,now,persist:async()=>false}),{saved:false,events:0}));
test('database failure propagates',async()=>assert.rejects(processMatch({current,previous:null,now,persist:async()=>{throw Error('offline')}}),/offline/));

test('local polling preserves official changes until official synchronization',async()=>{
 let previous={...current,venue:'B',closed:false,publishedPlayers:[],officialObserved:true,localObserved:true};
 const persist=async args=>{previous=args.p_next;return true};
 assert.equal((await processMatch({current,previous,now,scope:'local',persist})).events,1);
 assert.equal(previous.venue,'B');
 assert.deepEqual(previous.publishedPlayers,['p']);
 assert.equal((await processMatch({current,previous,now,scope:'official',persist})).events,1);
 assert.equal(previous.venue,'A');
});
test('official polling does not consume unpublished callup',async()=>{
 let previous={...current,closed:false,publishedPlayers:[],officialObserved:true,localObserved:true};
 const persist=async args=>{previous=args.p_next;return true};
 assert.equal((await processMatch({current,previous,now,scope:'official',persist})).events,0);
 assert.equal(previous.closed,false);
 assert.equal((await processMatch({current,previous,now,scope:'local',persist})).events,1);
});
test('first observation of either scope remains silent',async()=>{
 let previous=null;
 const persist=async args=>{previous=args.p_next;return true};
 assert.equal((await processMatch({current,previous,now,scope:'official',persist})).events,0);
 assert.equal((await processMatch({current,previous,now,scope:'local',persist})).events,0);
});
