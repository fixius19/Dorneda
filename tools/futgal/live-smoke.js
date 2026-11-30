const {chromium}=require('playwright');
const {extractPlayerStats}=require('./player-stats');
(async()=>{
 const browser=await chromium.launch({headless:true});
 try{
  const page=await browser.newPage();
  const url='https://www.futgal.es/pnfg/NPcd/NFG_CmpPartido?cod_primaria=1000120&CodActa=1478212&cod_acta=1478212';
  const response=await page.goto(url,{waitUntil:'domcontentloaded',timeout:45000});
  if(!response?.ok()) throw Error('Report unavailable');
  const ids=await page.locator('tr[onclick]').evaluateAll(rows=>rows.map(r=>(r.getAttribute('onclick')||'').match(/NFG_EstadisticasJugador[^'"]*[?&]jugador=(\d+)/i)?.[1]).filter(Boolean));
  if(!ids.length||new Set(ids).size!==ids.length) throw Error('Missing or duplicate official identifiers');
  const target=new URL('https://www.futgal.es/pnfg/NPcd/NFG_EstadisticasJugador');
  target.search=new URLSearchParams({cod_primaria:'5000274',jugador:ids[0],codacta:'1478212',nueva_ventana:''});
  const statsResponse=await page.goto(target.href,{waitUntil:'domcontentloaded',timeout:45000});
  if(!statsResponse?.ok()) throw Error('Statistics unavailable');
  await extractPlayerStats(page);
  console.log(JSON.stringify({uniqueIdentifiers:ids.length,statisticsValidated:true}));
 }finally{await browser.close();}
})().catch(()=>{console.error('Live FUTGAL smoke check failed');process.exitCode=1;});
