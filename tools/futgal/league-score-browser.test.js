'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
test('score digit reader rejects conflicting and missing values',async()=>{
 const browser=await chromium.launch({headless:true});
 try {
 const page=await browser.newPage();
 await page.setContent('<style>.pseudo::before{content:"4"}</style><span id="a">2</span><span id="b"><i class="fa-3"></i></span><span id="c"><i data-icon="5"></i></span><span id="d"><i class="pseudo"></i></span><span id="e"><i class="fa-3" data-icon="5"></i></span><span id="f"><i></i></span>');
 const source=require('node:fs').readFileSync(require.resolve('./actualizar-futgal.js'),'utf8');
 const start=source.indexOf('        function digit(root) {',source.indexOf('const scoresByFixture'));
 const end=source.indexOf('        const spans =',start);
 assert.ok(start>=0 && end>start);
 const reader=source.slice(start,end);
 const actual=await page.evaluate('(()=>{'+reader+";return ['a','b','c','d','e','f'].map(id=>digit(document.getElementById(id)));})()");
 assert.deepEqual(actual,[2,3,5,4,null,null]);
 } finally {await browser.close();}
});
