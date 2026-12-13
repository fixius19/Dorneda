export const LIVE_MATCH_WINDOW_MS = 2 * 60 * 60 * 1000;

export function isLiveFixture(match, now = Date.now()) {
  if (!match || match.status === 'FINALIZADO' || match.status === 'SUSPENDIDO') return false;
  if (match.home_score != null || match.away_score != null) return false;
  const kickoff = Date.parse(match.kickoff || '');
  if (!Number.isFinite(kickoff)) return false;
  const elapsed = now - kickoff;
  return elapsed >= 0 && elapsed < LIVE_MATCH_WINDOW_MS;
}

export function nextFixture(games, now = Date.now()) {
  const live = (games || [])
    .filter(match => isLiveFixture(match, now))
    .sort((a, b) => Date.parse(b.kickoff) - Date.parse(a.kickoff));
  if (live.length) return live[0];

  const today = new Date(now).toLocaleDateString('sv-SE', { timeZone: 'Europe/Madrid' });
  const clock = new Date(now).toLocaleTimeString('es-ES', {
    timeZone: 'Europe/Madrid', hour: '2-digit', minute: '2-digit'
  });
  return (games || [])
    .filter(match => match.home_score == null && match.status !== 'FINALIZADO' &&
      match.status !== 'SUSPENDIDO' && match.source_date &&
      (fixtureDay(match) > today || fixtureDay(match) === today &&
        (!fixtureTime(match) || fixtureTime(match) > clock)))
    .sort((a, b) => (fixtureDay(a) + 'T' + (fixtureTime(a) || '23:59'))
      .localeCompare(fixtureDay(b) + 'T' + (fixtureTime(b) || '23:59')))[0] || null;
}

function fixtureDay(match) {
  const value = match.source_date || '';
  if (/^\\d{2}-\\d{2}-\\d{4}$/.test(value)) return value.split('-').reverse().join('-');
  if (/^\\d{4}-\\d{2}-\\d{2}$/.test(value)) return value;
  return match.kickoff ? new Date(match.kickoff).toLocaleDateString('sv-SE', { timeZone: 'Europe/Madrid' }) : '';
}

function fixtureTime(match) {
  return match.source_time || (match.kickoff
    ? new Date(match.kickoff).toLocaleTimeString('es-ES', {
      timeZone: 'Europe/Madrid', hour: '2-digit', minute: '2-digit'
    }) : '');
}
