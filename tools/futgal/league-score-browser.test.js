'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
test('score digit reader rejects conflicting and missing values',async()=>{
 const browser=await chromium.launch({headless:true});
 try {
 const page=await browser.newPage();
 await page.setContent('<style>.pseudo::before{content:"4"}</style><span id="a">2</span><span id="b"><i class="fa-3"></i></span><span id="c"><i data-icon="5"></i></span><span id="d"><i class="pseudo"></i></span><span id="e"><i class="fa-3" data-icon="5"></i></span><span id="f"><i></i></span>');
 const actual=await page.evaluate(()=>{
        function digit(root) {
          const values = new Set();
          for (const el of [root,...root.querySelectorAll('i,span')]) {
            for (const pseudo of ['::before','::after']) {
              const v = getComputedStyle(el,pseudo).content.replace(/^["']|["']$/g,'').trim();
              if (/^\d+$/.test(v)) values.add(Number(v));
              // Font Awesome numeric glyphs may be exposed as Unicode codepoints.
              if (v.length === 1 && v.codePointAt(0) >= 0x30 && v.codePointAt(0) <= 0x39) values.add(v.codePointAt(0)-0x30);

            }
            for (const attr of ['data-icon','data-value','aria-label','title']) {
              const value = (el.getAttribute(attr)||'').trim();
              if (/^\d+$/.test(value)) values.add(Number(value));
            }
            for (const cls of el.classList) {
              const m = /^fa-(\d)$/.exec(cls);
              if (m) values.add(Number(m[1]));
            }
            if (el === root) {
              for (const script of el.querySelectorAll('script')) {
                const matches = [...script.textContent.matchAll(/content\s*:\s*["']([0-9]+)["']/gi)];
                for (const m of matches) values.add(Number(m[1]));
              }
            }
            const t = Array.from(el.childNodes).filter(n=>n.nodeType===3).map(n=>n.textContent).join('').trim();
            if (/^\d+$/.test(t)) values.add(Number(t));
          }
          return values.size===1 ? [...values][0] : null;
        }

 return ['a','b','c','d','e','f'].map(id=>digit(document.getElementById(id)));
 });
 assert.deepEqual(actual,[2,3,5,4,null,null]);
 } finally {await browser.close();}
});
