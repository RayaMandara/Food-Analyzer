/// Timezone helpers for computing the local "today" range in UTC.

function tzOffsetMs(tz: string, at: Date): number {
  const dtf = new Intl.DateTimeFormat('en-US', {
    timeZone: tz,
    hour12: false,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
  const map: Record<string, number> = {};
  for (const p of dtf.formatToParts(at)) {
    if (p.type !== 'literal') map[p.type] = parseInt(p.value, 10);
  }
  const asUtc = Date.UTC(
    map.year,
    map.month - 1,
    map.day,
    map.hour % 24,
    map.minute,
    map.second,
  );
  return asUtc - at.getTime();
}

/// UTC instant of local midnight (y-m-d) in [tz].
function localMidnightUtc(y: number, m: number, d: number, tz: string): Date {
  const guess = Date.UTC(y, m - 1, d);
  const offset = tzOffsetMs(tz, new Date(guess));
  return new Date(guess - offset);
}

/// Half-open UTC `[start, end)` covering the local day (in [timezone]) that
/// contains [now]. Consistent with the Flutter `todayRangeUtc`.
export function todayRangeUtc(
  timezone: string,
  now: Date = new Date(),
): { start: Date; end: Date } {
  let tz = timezone;
  try {
    new Intl.DateTimeFormat('en-US', { timeZone: tz });
  } catch {
    tz = 'UTC';
  }
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: tz,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(now);
  const [y, m, d] = parts.split('-').map(Number);
  return {
    start: localMidnightUtc(y, m, d, tz),
    end: localMidnightUtc(y, m, d + 1, tz), // Date.UTC rolls month overflow
  };
}
