import {writeFileSync,mkdtempSync,rmSync,readFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const dir=mkdtempSync(join(tmpdir(),'dorneda-crest-'));try{const bytes=readFileSync(new URL('../../Archivos/logo_dorneda.jpg',import.meta.url));if(bytes.length>2000000||bytes[0]!==255||bytes[1]!==216)throw Error('Invalid crest JPEG');const src=join(dir,'crest.jpg');writeFileSync(src,bytes);for(const n of [192,512]){const output=fileURLToPath(new URL('../public/icon-'+n+'.png',import.meta.url));execFileSync('convert',[src,'-auto-orient','-resize',Math.floor(n*.68)+'x'+Math.floor(n*.68),'-background','white','-gravity','center','-extent',n+'x'+n,'PNG32:'+output]);}}finally{rmSync(dir,{recursive:true,force:true})}
