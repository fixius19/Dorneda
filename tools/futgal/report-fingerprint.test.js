const test=require('node:test');
const assert=require('node:assert/strict');
const {reportFingerprint:f}=require('./report-fingerprint');
test('object key order does not change report fingerprint',()=>assert.equal(f({local:'A',resultado:{local:1,visitante:0}}),f({resultado:{visitante:0,local:1},local:'A'})));
test('same score with changed scorer or card changes fingerprint',()=>{const a={resultado:{local:1,visitante:0},goles:[{jugador:'A'}],tarjetas:[{jugador:'B'}]};assert.notEqual(f(a),f({...a,goles:[{jugador:'C'}]}));assert.notEqual(f(a),f({...a,tarjetas:[]}));});
test('array order remains significant and invalid reports are rejected',()=>{assert.notEqual(f({goles:[1,2]}),f({goles:[2,1]}));assert.throws(()=>f(null));});
