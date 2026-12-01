import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
for (const name of ['username-login','admin-accounts']) {
 const source=readFileSync('supabase/functions/'+name+'/index.ts','utf8');
 const helper=source.split('async function readBoundedJson')[1].split('Deno.serve')[0];
 const parse=new Function('return async function readBoundedJson'+helper.replace('req:Request','req'))();
 const req=body=>new Request('https://example.invalid',{method:'POST',body});
 const cases=[['valid','{"x":1}',true],['null','null',false],['array','[]',false],['malformed','{',false],['boundary',JSON.stringify({x:'a'.repeat(8184)}),true],['oversize',JSON.stringify({x:'a'.repeat(8185)}),false],['multibyte',JSON.stringify({x:'ñ'.repeat(5000)}),false],['invalid utf8',new Uint8Array([255]),false],['empty','',false]];
 for(const [label,body,ok] of cases){if(ok)await parse(req(body));else await assert.rejects(()=>parse(req(body)));console.log(name,label,'PASS');}
}
