import { ApiError } from "./http";

export function rateLimit(maxAttempts: number, windowMs = 60_000) {
  const attempts = new Map<string, number>();
  let expiresAt = 0;
  return (key: string) => {
    const now = Date.now();
    if (now >= expiresAt) {
      attempts.clear();
      expiresAt = now + windowMs;
    }
    const count = attempts.get(key) ?? 0;
    if (count >= maxAttempts || (count === 0 && attempts.size >= 10_000)) {
      throw new ApiError(429, "RATE_LIMITED", "Terlalu banyak percobaan. Coba lagi nanti.");
    }
    attempts.set(key, count + 1);
  };
}
