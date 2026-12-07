import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createECDH} from 'node:crypto';
import {testDevice} from './device-test.mjs';
const e=createECDH('prime256v1');e.generateKeys();
const id='12345678-1234-4234-8234-123456789abc';
const env={PUSH_DEVICE_ID:id,PUSH_CONFIRM:'SEND_ONE_TEST',PUSH_SUPABASE_KEY:'fake',PUSH_VAPID_PUBLIC_KEY:e.getPublicKey().toString('base64url'),PUSH_VAPID_PRIVATE_KEY:e.getPrivateKey().toString('base64url'),PUSH_VAPID_SUBJECT:'mailto:test@example.com'};
const row={id,endpoint:'https://fcm.googleapis.com/fcm/send/test',p256dh:'A'.repeat(87),auth:'A'.repeat(22)};
function fixture(rows=[row],status=201){
 let calls=0,reads=0;
 return {fetchImpl:async(url)=>{reads++;assert.equal(new URL(url).searchParams.get('id'),'eq.'+id);return {ok:true,json:async()=>rows}},library:{sendNotification:async()=>{calls++;return {statusCode:status}}},calls:()=>calls,reads:()=>reads};
}
test('exactly one send',async()=>{const f=fixture();assert.deepEqual(await testDevice({env,...f}),{accepted:1,status:201});assert.equal(f.calls(),1)});
for(const [name,patch] of [['missing confirmation',{PUSH_CONFIRM:''}],['invalid UUID',{PUSH_DEVICE_ID:'*'}],['wrong key',{PUSH_VAPID_PUBLIC_KEY:'wrong'}]]){
 test(name,async()=>{const f=fixture();await assert.rejects(testDevice({env:{...env,...patch},...f}));assert.equal(f.reads(),0);assert.equal(f.calls(),0)});
}
for(const [name,rows] of [['no device',[]],['multiple devices',[row,row]],['wrong device',[{...row,id:'other'}]],['untrusted endpoint',[{...row,endpoint:'https://example.com/push'}]],['invalid keys',[{...row,auth:'bad'}]]]){
 test(name,async()=>{const f=fixture(rows);await assert.rejects(testDevice({env,...f}));assert.equal(f.calls(),0)});
}
test('rejected delivery never retried',async()=>{const f=fixture([row],429);await assert.rejects(testDevice({env,...f}));assert.equal(f.calls(),1)});
