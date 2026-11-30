const {extractPlayerStats}=require('./player-stats');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function refreshStats(context, targets, cache={}, {limit=20,now=Date.now()}={}) {
 if(!Number.isInteger(limit)||limit<1||limit>50) throw Error('Invalid batch limit');
 const next={...cache}, failures=[]; let attempted=0;
 for(const t of targets){
  if(!/^\d+$/.test(t.futgal_id)||!/^\d+$/.test(t.report_id)||!t.competition_id||!t.team_id||!t.expectedHeading||!t.expectedTeam||!t.expectedCompetition||!t.expectedSeason) throw Error('Invalid target');
  const key=JSON.stringify([t.futgal_id,t.competition_id,t.team_id]);
  const age=now-Date.parse(next[key]?.fetched_at);
  if(next[key]?.schemaVersion===1&&age>=0&&age<86400000) continue;
  if(attempted>=limit) break;
  attempted++;
  let ok=false;
  for(let i=0;i<3;i++){
   const page=await context.newPage();
   try{
    const url=new URL('https://www.futgal.es/pnfg/NPcd/NFG_EstadisticasJugador');
    url.search=new URLSearchParams({cod_primaria:'5000274',jugador:t.futgal_id,codacta:t.report_id,nueva_ventana:''});
    const response=await page.goto(url.href,{waitUntil:'domcontentloaded',timeout:30000});
    if(!response?.ok()||new URL(page.url()).hostname!=='www.futgal.es') throw Error('Unexpected response');
    const identity=await page.locator('form[name="BuscaNFG_CMP"]').innerText({timeout:5000});
    const norm=s=>s.replace(/\s+/g,' ').trim().toUpperCase();
    if(![t.expectedHeading,t.expectedTeam,t.expectedCompetition,t.expectedSeason].every(v=>norm(identity).includes(norm(v)))) throw Error('Identity mismatch');
    const stats=await extractPlayerStats(page);
    next[key]={...stats,futgal_id:t.futgal_id,competition_id:t.competition_id,team_id:t.team_id,fetched_at:new Date().toISOString(),schemaVersion:1};
    ok=true;
   }catch(e){if(i===2) failures.push({key,reason:'fetch_or_validation_failed'});}
   finally{await page.close();}
   if(ok) break;
   await sleep(2000*(i+1));
  }
  await sleep(1500);
 }
 return {cache:next,attempted,failures};
}
module.exports={refreshStats};
