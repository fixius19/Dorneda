'use strict';
function readLeagueScores(fixtures) {
        const norm = s => String(s || '').replace(/\s+/g,' ').trim().toLowerCase();
        function digit(root) {
          const values = new Set();
          const visibleText = new Set();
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
            if (/^\d+$/.test(t) && el.getClientRects().length && getComputedStyle(el).visibility === 'visible') visibleText.add(Number(t));
          }
          const selected = values.size ? values : visibleText;
          return selected.size===1 ? [...selected][0] : null;
        }
        const spans = [...document.querySelectorAll('.wid2_resultado_cerrada')];
        if (spans.length === 0) return {scores:fixtures.map(()=>null),diagnostic:{containers:0}};
        const diagnostic = {containers:spans.length, readable:spans.filter(s=>Number.isInteger(digit(s))).length, noPair:0, ambiguousPair:0, status:0, unreadablePair:0};

        const scores = fixtures.map(f => {
          const candidates = new Set();
          for (const span of spans) {
            for (let parent=span.parentElement;parent && parent!==document.body;parent=parent.parentElement) {
              const sides = [...parent.querySelectorAll('.wid2_resultado_cerrada')];
              if (sides.length>2) break;
              if (sides.length!==2) continue;
              const lines = parent.innerText.split(/\r?\n/).map(norm);
              if (!lines.includes(norm(f.local)) || !lines.includes(norm(f.visitante)) || !lines.includes(norm(f.fecha))) continue;
              if (lines.indexOf(norm(f.local))>=lines.indexOf(norm(f.visitante))) continue;
              candidates.add(parent);
              break;
            }
          }
          if (candidates.size!==1) { diagnostic[candidates.size===0?'noPair':'ambiguousPair']++; return null; }
          const parent=[...candidates][0];
          if (/suspend|aplaz|pendiente|cancelad/i.test(parent.innerText)) { diagnostic.status++; return null; }
          const sides=[...parent.querySelectorAll('.wid2_resultado_cerrada')];
          const scores=sides.map(digit);
          if (!scores.every(Number.isInteger)) { diagnostic.unreadablePair++; return null; }
          return scores;
        });
        diagnostic.unreadableShapes = spans.filter(s=>digit(s)===null).slice(0,16).map(s=>({
          elements:[s,...s.querySelectorAll('i,span')].map(el=>({
            tag:el.tagName,
            numericClasses:[...el.classList].filter(x=>/^fa-[0-9]+$/.test(x)),
            pseudoCodepoints:['::before','::after'].map(p=>Array.from(getComputedStyle(el,p).content||'').slice(0,12).map(ch=>ch.codePointAt(0))),
            attributes:['data-icon','data-value','aria-label','title'].filter(a=>el.hasAttribute(a)),
            numericText:/^\s*\d+\s*$/.test(el.textContent||'')
          })),
          scriptCount:s.querySelectorAll('script').length,
          scriptShapes:[...s.querySelectorAll('script')].map(el=>({length:el.textContent.length,hasContent:/content\s*:/i.test(el.textContent),hasUnicodeEscape:/\\(?:u[0-9a-f]{4}|[0-9a-f]{2,6})/i.test(el.textContent)}))
        }));
        return {scores,diagnostic};
      }
module.exports = {readLeagueScores};
