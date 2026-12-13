export const DORNEDA_LIVE_REFRESH_OFFSETS = Object.freeze([45,50,55,120,125,130,135,140,145]);

export function dueDornedaLiveRefreshOffset(elapsedMinutes) {
  if (!Number.isFinite(elapsedMinutes) || elapsedMinutes < 0) return null;
  return DORNEDA_LIVE_REFRESH_OFFSETS.find(offset =>
    elapsedMinutes >= offset && elapsedMinutes < offset + 5
  ) ?? null;
}
