import { describe, expect, test } from 'bun:test';
import { fetchVerifiedPlacePhotos, type VerifiedPlace } from '../apps/server/src/modules/catalog/places-photos';

const registry: Record<string, VerifiedPlace> = { item: { placeId: 'verified_123', branchVerified: true, photosReviewed: true } };

describe('verified Places photos', () => {
  test('never contacts Google for unverified listings or disabled feature', async () => {
    let calls = 0;
    const transport: typeof fetch = async () => { calls++; throw new Error('unexpected'); };
    expect(await fetchVerifiedPlacePhotos({ experienceId: 'other', enabled: true, apiKey: 'test', registry, transport })).toEqual([]);
    expect(await fetchVerifiedPlacePhotos({ experienceId: 'item', enabled: false, apiKey: 'test', registry, transport })).toEqual([]);
    expect(calls).toBe(0);
  });

  test('retrieves at most five fresh photos with attribution', async () => {
    let calls = 0;
    const transport: typeof fetch = async (input) => {
      calls++;
      if (String(input).endsWith('/verified_123')) return Response.json({ id: 'verified_123', photos: Array.from({ length: 6 }, (_, i) => ({ name: `places/verified_123/photos/photo_${i}`, googleMapsUri: 'https://maps.google.com/', authorAttributions: [{ displayName: 'Author', uri: 'https://maps.google.com/' }] })) });
      return Response.json({ photoUri: 'https://lh3.googleusercontent.com/example' + calls });
    };
    const photos = await fetchVerifiedPlacePhotos({ experienceId: 'item', enabled: true, apiKey: 'test', registry, transport });
    expect(photos).toHaveLength(5);
    expect(photos[0]?.authors[0]?.displayName).toBe('Author');
    expect(calls).toBe(6);
  });

  test('rejects a response for another branch before requesting media', async () => {
    let calls = 0;
    const transport: typeof fetch = async () => {
      calls++;
      return Response.json({ id: 'other_branch', photos: [{ name: 'places/other_branch/photos/photo' }] });
    };
    expect(await fetchVerifiedPlacePhotos({ experienceId: 'item', enabled: true, apiKey: 'test', registry, transport })).toEqual([]);
    expect(calls).toBe(1);
  });

  test('falls back on empty, timeout, 403 and 429 responses', async () => {
    const transports: Array<typeof fetch> = [
      async () => Response.json({ id: 'verified_123', photos: [] }),
      async () => { throw new DOMException('Timed out', 'TimeoutError'); },
      async () => new Response(null, { status: 403 }),
      async () => new Response(null, { status: 429 }),
    ];
    for (const transport of transports) {
      expect(await fetchVerifiedPlacePhotos({ experienceId: 'item', enabled: true, apiKey: 'test', registry, transport })).toEqual([]);
    }
  });
});
