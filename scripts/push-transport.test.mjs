import test from 'node:test';
import assert from 'node:assert/strict';
import {createPushTransport} from './push-transport.mjs';
test('validates endpoints and keys before transport',async()=>{
 let calls=0;
 const send=createPushTransport({library:{sendNotification:async(s,p,o)=>{calls++;assert.equal(o.timeout,10000);assert.equal(o.TTL,3600);return {statusCode:201}}},subject:'mailto:test@example.invalid',publicKey:'test',privateKey:'test'});
 const r={endpoint:'https://fcm.googleapis.com/test',p256dh:'A'.repeat(87),auth:'B'.repeat(22)};
 await assert.rejects(send({...r,endpoint:'https://localhost/test'},{}));
 await assert.rejects(send({...r,auth:'bad'},{}));
 assert.equal(await send(r,{title:'Dorneda',body:'Aviso'}),201);
 assert.equal(calls,1);
});
