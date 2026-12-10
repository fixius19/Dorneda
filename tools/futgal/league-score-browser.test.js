'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {chromium}=require('playwright');
const {readLeagueScores}=require('./league-score-reader.js');
test('shared reader associates fixtures and rejects ambiguous or missing scores',async()=>{
 const browser=await chromium.launch({headless:true});
 try {
 const page=await browser.newPage();
 const date='13-09-2026';
 const fixture=(i)=>({local:'Home '+i,visitante:'Away '+i,fecha:date});
 const row=(i,a,b,status='')=>'<section><div>Home '+i+'</div><div>'+date+'</div><div><span class="wid2_resultado_cerrada">'+a+'</span><span class="wid2_resultado_cerrada">'+b+'</span></div><div>Away '+i+'</div><div>'+status+'</div></section>';
 await page.setContent('<style>.pseudo::before{content:"4"}</style>'+row(1,'2','<i class="fa-3"></i>0')+row(2,'<i data-icon="5"></i>','<i class="pseudo"></i>')+row(3,'<i class="fa-3" data-icon="5"></i>','1')+row(4,'<i></i>','1')+row(5,'1','2','Aplazado')+row(6,'1','2')+row(6,'1','2'));
 const actual=await page.evaluate(readLeagueScores,[1,2,3,4,5,6,7].map(fixture));
 assert.deepEqual(actual.scores,[[2,3],[5,4],null,null,null,null,null]);
 assert.equal(actual.diagnostic.unreadablePair,2);
 assert.equal(actual.diagnostic.status,1);
 assert.equal(actual.diagnostic.ambiguousPair,1);
 assert.equal(actual.diagnostic.noPair,1);
 await page.setContent('<div>No scores</div>');
 assert.deepEqual(await page.evaluate(readLeagueScores,[fixture(1)]),{scores:[null],diagnostic:{containers:0}});
 } finally {await browser.close();}
});
