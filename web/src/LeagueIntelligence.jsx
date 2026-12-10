import React,{useState,useMemo} from 'react';
const scored=m=>Number.isInteger(m.home_score)&&Number.isInteger(m.away_score)&&m.home_score>=0&&m.away_score>=0;
const date=m=>Date.parse(m.kickoff)||Date.parse((m.source_date||'').split('-').reverse().join('-'))||0;
const points=(a,b)=>a>b?3:a===b?1:0;
const involved=(m,t)=>m.home_team_id===t||m.away_team_id===t;
function poisson(x){const p=[Math.exp(-x)];for(let i=1;i<=30;i++)p.push(p[i-1]*x/i);return p}
export function forecast(matches,home,away){
 const ms=matches.filter(scored),h=ms.filter(m=>m.home_team_id===home),a=ms.filter(m=>m.away_team_id===away);
 if(h.length<3||a.length<3)return null;
 const mean=(rows,key)=>rows.reduce((s,m)=>s+m[key],0)/rows.length;
 const x=Math.min(12,(mean(h,'home_score')+mean(a,'home_score'))/2),y=Math.min(12,(mean(h,'away_score')+mean(a,'away_score'))/2);
 const hp=poisson(x),ap=poisson(y),p=[0,0,0];for(let i=0;i<hp.length;i++)for(let j=0;j<ap.length;j++)p[i>j?0:i===j?1:2]+=hp[i]*ap[j];
 const total=p.reduce((s,v)=>s+v,0);return {x,y,p:p.map(v=>v/total),h:h.length,a:a.length};
}
export function RivalForecast({matches,rival,own,name,next,scope}){
 const [venue,V]=useState('auto');
 const fixture=next&&involved(next,rival)?next:null;
 const home=venue==='home'||(venue==='auto'&&(!fixture||fixture.home_team_id===own))?own:rival,away=home===own?rival:own;
 const competition=scope==='all'?(fixture?.competition_id||null):scope;
 const ms=competition?matches.filter(m=>m.competition_id===competition):[];
 const f=forecast(ms,home,away);
 return <details className="sports-report"><summary>Pronóstico estadístico</summary><label>Campo<select value={venue} onChange={e=>V(e.target.value)}><option value="auto">Automático (local si no hay encuentro)</option><option value="home">Dorneda local</option><option value="away">Dorneda visitante</option></select></label><p>{name(home)} – {name(away)} · {competition||'Selecciona una competición'}</p>{f?<><div className="analysis-kpis">{f.p.map((p,i)=><article key={i}><small>{[name(home),'Empate',name(away)][i]}</small><strong>{(p*100).toFixed(1)}%</strong></article>)}</div><p>Goles esperados: {f.x.toFixed(2)} – {f.y.toFixed(2)}. Muestra local: {f.h}; visitante: {f.a}.</p></>:<p>Muestra insuficiente: mínimo tres partidos por equipo en el campo correspondiente.</p>}<small>Modelo Poisson independiente, orientativo y sin calibración histórica. No considera bajas ni alineaciones.</small></details>
}
export function alternative(matches,ids,mode){
 const ms=matches.filter(scored).sort((a,b)=>date(a)-date(b)||a.round_number-b.round_number);
 const rounds=Math.max(0,...matches.map(m=>Number(m.round_number)||0)),half=Math.ceil(rounds/2);
 return ids.map(id=>{let rows=ms.filter(m=>involved(m,id));if(mode==='recent')rows=rows.slice(-5);if(mode==='home')rows=rows.filter(m=>m.home_team_id===id);if(mode==='away')rows=rows.filter(m=>m.away_team_id===id);if(mode==='first')rows=rows.filter(m=>m.round_number>0&&m.round_number<=half);if(mode==='second')rows=rows.filter(m=>m.round_number>half);let gf=0,gc=0,pts=0;for(const m of rows){const h=m.home_team_id===id,a=h?m.home_score:m.away_score,b=h?m.away_score:m.home_score;gf+=a;gc+=b;pts+=points(a,b)}return {id,pj:rows.length,gf,gc,pts}}).sort((a,b)=>b.pts-a.pts||(b.gf-b.gc)-(a.gf-a.gc)||b.gf-a.gf||String(a.id).localeCompare(String(b.id)));
}
export function LeagueIntelligence({matches,standings,name,team}){
 const [mode,M]=useState('recent'),[edits,E]=useState({}),[visible,Visible]=useState(5);
 const ids=standings.map(s=>s.team_id),pending=matches.filter(m=>m.home_score==null&&m.away_score==null&&m.status!=='SUSPENDIDO'&&ids.includes(m.home_team_id)&&ids.includes(m.away_team_id));
 const rows=useMemo(()=>alternative(matches,ids,mode),[matches,standings,mode]);
 const predictions=useMemo(()=>new Map(pending.map(m=>[m.id,forecast(matches,m.home_team_id,m.away_team_id)])),[matches,standings]);
 const projected=standings.map(s=>({id:s.team_id,pts:s.points??0,expected:s.points??0,remaining:0,unmodeled:0}));
 const map=new Map(projected.map(r=>[r.id,r]));
 for(const m of pending){const h=map.get(m.home_team_id),a=map.get(m.away_team_id);h.remaining++;a.remaining++;const e=edits[m.id],valid=e&&e[0]!==''&&e[1]!==''&&e.every(v=>/^\d{1,2}$/.test(v));if(valid){h.expected+=points(+e[0],+e[1]);a.expected+=points(+e[1],+e[0]);continue}const f=predictions.get(m.id);if(f){h.expected+=3*f.p[0]+f.p[1];a.expected+=3*f.p[2]+f.p[1]}else{h.unmodeled++;a.unmodeled++}}
 projected.sort((a,b)=>b.expected-a.expected||String(a.id).localeCompare(String(b.id)));
 return <><details className="sports-report"><summary>Clasificaciones alternativas</summary><label>Ámbito<select value={mode} onChange={e=>M(e.target.value)}>{[['recent','Últimos cinco partidos'],['home','Local'],['away','Visitante'],['first','Primera vuelta'],['second','Segunda vuelta']].map(([v,l])=><option key={v} value={v}>{l}</option>)}</select></label><div className="table"><table><thead><tr>{['Equipo','PJ','GF','GC','Pts'].map(v=><th key={v}>{v}</th>)}</tr></thead><tbody>{rows.map(r=><tr key={r.id} className={r.id===team?'own':''}><td>{name(r.id)}</td><td>{r.pj}</td><td>{r.gf}</td><td>{r.gc}</td><td>{r.pts}</td></tr>)}</tbody></table></div><small>Puntos deportivos; desempate por diferencia general y goles, no criterio federativo. Vueltas según jornadas del calendario cargado.</small></details><details className="sports-report"><summary>Simulador de temporada</summary><p>Proyección por puntos esperados, partiendo de los puntos oficiales. Los resultados manuales sustituyen al modelo.</p><button onClick={()=>E({})}>Restablecer simulación</button><div className="table"><table><thead><tr>{['Equipo','Pts actuales','Pendientes','Pts proyectados','Sin estimar'].map(v=><th key={v}>{v}</th>)}</tr></thead><tbody>{projected.map(r=><tr key={r.id} className={r.id===team?'own':''}><td>{name(r.id)}</td><td>{r.pts}</td><td>{r.remaining}</td><td>{r.expected.toFixed(1)}</td><td>{r.unmodeled}</td></tr>)}</tbody></table></div><small>Proyección parcial si hay partidos sin estimar; no es una predicción de posición oficial ni aplica desempates federativos.</small><h3>Resultados hipotéticos</h3>{pending.slice(0,visible).map(m=><div key={m.id} className="lineups"><span>{name(m.home_team_id)} – {name(m.away_team_id)}</span>{[0,1].map(i=><label key={i}>{i?'Visitante':'Local'}<input inputMode="numeric" maxLength={2} value={edits[m.id]?.[i]??''} onChange={e=>{const v=e.target.value;if(!/^\d{0,2}$/.test(v))return;E(old=>{const pair=[...(old[m.id]||['',''])];pair[i]=v;return {...old,[m.id]:pair}})}}/></label>)}</div>)}{pending.length>visible&&<button onClick={()=>Visible(v=>v+5)}>Mostrar 5 más</button>}</details></>
}
