/** Place IDs are added only after a human has verified the exact merchant branch. */
export type VerifiedPlace = { placeId: string; branchVerified: true; photosReviewed: true };
export type PhotoAttribution = { displayName: string; uri: string };
export type PlacesPhoto = { url: string; googleMapsUri: string; authors: PhotoAttribution[] };

// No merchant from dataset v1.3 has passed branch and photo review yet.
export const verifiedPlaces: Readonly<Record<string, VerifiedPlace>> = Object.freeze({});

type GooglePhoto = { name?: string; googleMapsUri?: string; authorAttributions?: Array<{ displayName?: string; uri?: string }> };
type Transport = typeof fetch;

export async function fetchVerifiedPlacePhotos(options: {
  experienceId: string;
  enabled: boolean;
  apiKey?: string;
  registry?: Readonly<Record<string, VerifiedPlace>>;
  transport?: Transport;
}): Promise<PlacesPhoto[]> {
  const place = (options.registry ?? verifiedPlaces)[options.experienceId];
  if (!options.enabled || !options.apiKey || !place?.branchVerified || !place.photosReviewed || !/^[A-Za-z0-9_-]+$/.test(place.placeId)) return [];
  const transport = options.transport ?? fetch;
  const signal = AbortSignal.timeout(8000);
  const headers = { "X-Goog-Api-Key": options.apiKey, "X-Goog-FieldMask": "id,photos" };
  try {
    const response = await transport(`https://places.googleapis.com/v1/places/${place.placeId}`, { headers, signal, redirect: "error" });
    if (!response.ok) return [];
    const result = await response.json() as { id?: string; photos?: GooglePhoto[] };
    if (result.id !== place.placeId || !Array.isArray(result.photos)) return [];
    const photos: PlacesPhoto[] = [];
    const seen = new Set<string>();
    for (const photo of result.photos.slice(0, 5)) {
      if (signal.aborted) break;
      try {
        if (!photo.name?.startsWith(`places/${place.placeId}/photos/`) || !/^places\/[A-Za-z0-9_-]+\/photos\/[A-Za-z0-9_-]+$/.test(photo.name) || !photo.googleMapsUri) continue;
        const mapsUri = new URL(photo.googleMapsUri);
        if (mapsUri.protocol !== 'https:' || !['google.com', 'maps.google.com', 'www.google.com'].includes(mapsUri.hostname)) continue;
        const media = await transport(`https://places.googleapis.com/v1/${photo.name}/media?maxWidthPx=1080&skipHttpRedirect=true`, { headers: { "X-Goog-Api-Key": options.apiKey }, signal, redirect: "error" }).catch(() => null);
        if (!media) continue;
        if (!media.ok) continue;
        const data = await media.json() as { photoUri?: string };
        if (!data.photoUri) continue;
        const uri = new URL(data.photoUri);
        if (uri.protocol !== 'https:' || !(uri.hostname === 'googleusercontent.com' || uri.hostname.endsWith('.googleusercontent.com'))) continue;
        const authors = (photo.authorAttributions ?? []).map((author) => ({ displayName: author.displayName ?? '', uri: author.uri ?? '' }));
        if (authors.some((author) => {
          if (!author.displayName || !author.uri) return true;
          try { return new URL(author.uri).protocol !== 'https:'; } catch { return true; }
        })) continue;
        if (seen.has(data.photoUri)) continue;
        seen.add(data.photoUri);
        photos.push({ url: data.photoUri, googleMapsUri: photo.googleMapsUri, authors });
      } catch {
        // A malformed or expired photo must not discard the other photos.
      }
    }
    return photos;
  } catch {
    return [];
  }
}
