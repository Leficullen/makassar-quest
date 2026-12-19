import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';
import vm from 'node:vm';

const html = await readFile(new URL('../web/index.html', import.meta.url), 'utf8');
const script = html.match(/<script>\s*([\s\S]*?)\s*<\/script>/)?.[1];
assert.ok(script);

function environment(routeResponse) {
  const calls = [];
  const tab = { opener: 'initial' };
  const window = { open: (url) => { calls.push(url); return tab; } };
  const google = { maps: { importLibrary: async (name) => {
    assert.equal(name, 'routes');
    return { Route: { computeRoutes: async (request) => {
      calls.push(request);
      return routeResponse;
    } } };
  } } };
  vm.runInNewContext(script, { window, google, setTimeout, clearTimeout, document: {} });
  return { window, calls, tab };
}

test('web routes bridge sends driving request and serializes results', async () => {
  const { window, calls } = environment({ routes: [{
    path: [{ lat: -5.1, lng: 119.4 }, { lat: () => -5.2, lng: () => 119.5 }],
    distanceMeters: 2300, durationMillis: 600000,
  }] });
  const input = JSON.stringify({ origin: {lat: -5.1, lng: 119.4}, destination: {lat: -5.2, lng: 119.5} });
  const result = JSON.parse(await window.makassarComputeRoute(input));
  assert.equal(calls[0].travelMode, 'DRIVING');
  assert.deepEqual(Array.from(calls[0].fields), ['path', 'distanceMeters', 'durationMillis', 'warnings']);
  assert.equal(result.path.length, 2);
  assert.equal(result.distanceMeters, 2300);
});

test('no route rejects, external directions uses destination and separates opener', async () => {
  const { window, calls, tab } = environment({ routes: [] });
  await assert.rejects(window.makassarComputeRoute('{}'), /NO_ROUTE/);
  assert.equal(window.makassarOpenGoogleMaps(-5.1, 119.4), true);
  assert.match(calls[1], /^https:\/\/www\.google\.com\/maps\/dir\/\?api=1&destination=-5\.1%2C119\.4/);
  assert.equal(tab.opener, null);
});
