import {writeFileSync} from 'node:fs';
import {deflateSync} from 'node:zlib';
function chunk(type,data){const t=Buffer.from(type),b=Buffer.concat([t,data]);let crc=0xffffffff;for(const x of b){crc^=x;for(let i=0;i<8;i++)crc=(crc>>>1)^((crc&1)?0xedb88320:0)}const h=Buffer.alloc(4),c=Buffer.alloc(4);h.writeUInt32BE(data.length);c.writeUInt32BE((crc^0xffffffff)>>>0);return Buffer.concat([h,b,c])}
for(const n of [192,512]){
 const raw=Buffer.alloc(n*(1+n*3));for(let y=0;y<n;y++)for(let x=0;x<n;x++){const u=(x+.5)/n,v=(y+.5)/n;const outer=u>=.30&&u<=.48&&v>=.25&&v<=.75||((u-.48)/.25)**2+((v-.5)/.25)**2<=1&&u>=.48;const inner=u>=.40&&u<=.48&&v>=.35&&v<=.65||((u-.48)/.14)**2+((v-.5)/.15)**2<=1&&u>=.48;const p=y*(1+n*3)+1+x*3;raw.set(outer&&!inner?[255,255,255]:[20,83,45],p)}
 const h=Buffer.alloc(13);h.writeUInt32BE(n,0);h.writeUInt32BE(n,4);h[8]=8;h[9]=2;
 writeFileSync(new URL('../public/icon-'+n+'.png',import.meta.url),Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',h),chunk('IDAT',deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]));
}
