'use strict';
const {createHash}=require('node:crypto');
function canonical(value){
 if(Array.isArray(value))return value.map(canonical);
 if(value!==null&&typeof value==='object')return Object.fromEntries(Object.keys(value).sort().map(key=>[key,canonical(value[key])]));
 return value;
}
function reportFingerprint(acta){
 if(!acta||typeof acta!=='object'||Array.isArray(acta))throw new TypeError('Invalid report');
 return createHash('sha256').update(JSON.stringify(canonical(acta))).digest('hex');
}
module.exports={reportFingerprint};
