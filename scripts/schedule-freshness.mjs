import {appendFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';

export const RECENT_SUCCESS_WINDOW_MS = 90 * 60 * 1000;

export function hasRecentSuccessfulSync(rows, now = Date.now()) {
  const cutoff = now - RECENT_SUCCESS_WINDOW_MS;
  return rows.some(row => {
    if (row?.status !== 'success') return false;
    const timestamp = Date.parse(row.started_at);
    return Number.isFinite(timestamp) && timestamp >= cutoff && timestamp <= now + 5 * 60 * 1000;
  });
}

function output(proceed) {
  if (process.env.GITHUB_OUTPUT) {
    appendFileSync(process.env.GITHUB_OUTPUT, `proceed=${proceed}\n`);
  }
}

async function main() {
  try {
    const url = process.env.SUPABASE_URL;
    const key = process.env.SUPABASE_SECRET_KEY;
    if (url !== 'https://vychztxbjsuimpoctlxi.supabase.co' || !key?.startsWith('sb_secret_')) {
      throw new Error('Supabase schedule guard credentials or target are invalid');
    }

    const endpoint = new URL('/rest/v1/sync_runs', url);
    endpoint.search = new URLSearchParams({
      select: 'id,started_at,status',
      status: 'eq.success',
      started_at: `gte.${new Date(Date.now() - RECENT_SUCCESS_WINDOW_MS).toISOString()}`,
      order: 'started_at.desc',
      limit: '1'
    }).toString();

    const response = await fetch(endpoint, {
      headers: {apikey: key},
      signal: AbortSignal.timeout(10000),
      redirect: 'error'
    });
    if (!response.ok) throw new Error(`Supabase freshness query returned HTTP ${response.status}`);
    const rows = await response.json();

    if (hasRecentSuccessfulSync(rows)) {
      console.log('A successful FUTGAL sync exists in the last 90 minutes; this recovery schedule is safely skipped.');
      output(false);
      return;
    }

    console.log('No successful FUTGAL sync in the last 90 minutes; continuing with the scheduled synchronization.');
    output(true);
  } catch (error) {
    console.log(`::warning::FUTGAL freshness check unavailable; continuing to avoid missing a scheduled sync (${error.message})`);
    output(true);
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main();
}
