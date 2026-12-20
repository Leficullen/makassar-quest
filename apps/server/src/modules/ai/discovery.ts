export type Geo = { latitude: number; longitude: number };

export type DiscoveryContext = {
  interests: string[];
  durationMinutes: number | null;
  budgetMaxIdr: number | null;
  area: string | null;
  keywords?: string[];
};

type Candidate = {
  id: string;
  category: string;
  name?: string;
  description?: string;
  durationMinutes: number | null;
  priceMaxIdr: number | null;
  location: Geo | null;
  area: string | null;
  isDemo: boolean;
};

type Factor = { weight: number; score: number; reason: string | null };

function straightLineKm(a: Geo, b: Geo) {
  const rad = Math.PI / 180;
  const latitude = Math.sin((b.latitude - a.latitude) * rad / 2);
  const longitude = Math.sin((b.longitude - a.longitude) * rad / 2);
  const h = latitude ** 2 + Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * longitude ** 2;
  return 6371 * 2 * Math.asin(Math.min(1, Math.sqrt(h)));
}

export function rankExperiences<T extends Candidate>(
  candidates: T[], preferences: DiscoveryContext, location: Geo | null,
  explored: ReadonlySet<string> | null, rewarded: ReadonlySet<string>,
) {
  const { interests, durationMinutes, budgetMaxIdr, area } = preferences;
  const keywords = (preferences.keywords ?? [])
    .map((term) => term.trim().toLowerCase())
    .filter((term) => term.length >= 2);
  const filtered = candidates.filter((item) =>
    (durationMinutes === null || item.durationMinutes === null || item.durationMinutes <= durationMinutes) &&
    (budgetMaxIdr === null || item.priceMaxIdr === null || item.priceMaxIdr <= budgetMaxIdr) &&
    (!area || item.area?.toLowerCase() === area.toLowerCase()),
  );
  const matchesKeyword = (item: T) => {
    if (!keywords.length) return false;
    const haystack = `${item.name ?? ""} ${item.description ?? ""}`.toLowerCase();
    return keywords.some((term) => haystack.includes(term));
  };
  const keywordMatched = keywords.length ? filtered.filter(matchesKeyword) : [];
  const pool = keywordMatched.length ? keywordMatched : filtered;

  return pool.map((experience) => {
    const distanceKm = location && experience.location && !experience.isDemo
      ? straightLineKm(location, experience.location)
      : null;
    const factors: Factor[] = [];
    const add = (weight: number, score: number, reason: string) => {
      factors.push({ weight, score, reason: score > 0 ? reason : null });
    };

    if (keywordMatched.length) add(0.40, 1, "Sesuai topik yang kamu cari");
    if (interests.length) add(0.35, Number(interests.includes(experience.category)), "Sesuai minat yang kamu pilih");
    if (distanceKm !== null) add(0.25, Math.max(0, 1 - distanceKm / 10), "Dekat berdasarkan jarak garis lurus");
    if (durationMinutes !== null && experience.durationMinutes !== null) {
      add(0.20, Math.min(experience.durationMinutes / durationMinutes, 1), "Sesuai waktu yang tersedia");
    }
    if (explored) add(0.15, Number(!explored.has(experience.id)), "Belum kamu jelajahi");
    add(0.05, Number(rewarded.has(experience.id)), "Termasuk syarat reward simulasi");

    const totalWeight = factors.reduce((sum, factor) => sum + factor.weight, 0);
    const weightedScore = factors.reduce((sum, factor) => sum + factor.weight * factor.score, 0);
    const reasons = factors.flatMap(({ reason }) => reason ? [reason] : []);
    if (budgetMaxIdr !== null && experience.priceMaxIdr === null) reasons.push("Biaya belum diketahui");
    if (durationMinutes !== null && experience.durationMinutes === null) reasons.push("Durasi belum diketahui");
    return {
      experience,
      score: Math.min(1, weightedScore / totalWeight),
      distanceKm: distanceKm === null ? null : Math.round(distanceKm * 10) / 10,
      reason: reasons.length ? reasons.join(". ") : "Pengalaman tersedia di katalog",
    };
  }).sort((a, b) => b.score - a.score || a.experience.id.localeCompare(b.experience.id)).slice(0, 5);
}
