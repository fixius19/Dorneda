// Playwright page parser; no writes or network requests.
async function extractPlayerStats(page) {
  return page.evaluate(() => {
    const clean = s => (s || '').replace(/\s+/g,' ').trim();
    const tables = new Map();
    for (const table of document.querySelectorAll('table')) {
      const title = clean(table.querySelector('thead th')?.textContent);
      if (!['Partidos','Sanciones','Goles'].includes(title)) continue;
      if (tables.has(title)) throw new Error('Duplicate statistics table');
      const rows = new Map();
      for (const tr of table.querySelectorAll('tr')) {
        const cells = tr.querySelectorAll('td');
        if (cells.length === 2) rows.set(clean(cells[0].textContent),clean(cells[1].textContent));
      }
      tables.set(title,rows);
    }
    const integer = (table,label) => {
      const raw = tables.get(table)?.get(label);
      if (!/^\d+$/.test(raw || '')) throw new Error('Missing or invalid statistic: '+table+'/'+label);
      const n = Number(raw);
      if (!Number.isSafeInteger(n)) throw new Error('Invalid integer');
      return n;
    };
    const stats = {
      called_up:integer('Partidos','Convocados'),
      starts:integer('Partidos','Titular'),
      bench:integer('Partidos','Suplente'),
      played:integer('Partidos','Jugados'),
      goals:integer('Goles','Total'),
      yellow_cards:integer('Sanciones','Tarjeta amarilla'),
      double_yellow_cards:integer('Sanciones','Doble tarjeta amarilla'),
      red_cards:integer('Sanciones','Tarjeta roja')
    };
    if(stats.starts+stats.bench!==stats.called_up || stats.played>stats.called_up) throw new Error('Inconsistent participation totals');
    return stats;
  });
}
module.exports = {extractPlayerStats};
