const { test, expect } = require('@playwright/test');
const { ready, semantics, watch } = require('../helpers.cjs');

// The pictures of the old landing's team section; the list empties when the new landing replaces it.
const ALLOWED = [96847443, 145404641, 118774478, 72881364]
  .map((id) => `https://avatars.githubusercontent.com/u/${id}?s=200`);

/** Records every refusal of the content policy, from before the page's first script. */
async function violations(page) {
  await page.addInitScript(() => {
    window.__blocked = [];
    document.addEventListener('securitypolicyviolation', (e) => window.__blocked.push(e.blockedURI));
  });
  return () => page.evaluate(() => window.__blocked);
}

for (const path of ['/', '/index.html', '/main.dart.js', '/version.json']) {
  test(`the four security headers are on ${path}`, async ({ request }) => {
    const res = await request.get(path);
    expect(res.status()).toBe(200);
    const headers = res.headers();
    expect(headers['content-security-policy']).toContain("default-src 'self'");
    expect(headers['content-security-policy']).toContain("connect-src 'self' data: blob: https://apibits.kire.ovh;");
    expect(headers['x-content-type-options']).toBe('nosniff');
    expect(headers['referrer-policy']).toBe('strict-origin-when-cross-origin');
    expect(headers['permissions-policy']).toBe('microphone=(self), camera=(), geolocation=()');
  });
}

// A wrong name would still answer 200 with index.html, so the type is checked too.
test('every icon that the page and the manifest name is there', async ({ request }) => {
  const html = await (await request.get('/index.html')).text();
  const linked = [...html.matchAll(/<link rel="(?:apple-touch-)?icon"[^>]*href="([^"]+)"/g)].map((m) => m[1]);
  const manifest = await (await request.get('/manifest.json')).json();
  const icons = [...linked, ...manifest.icons.map((icon) => icon.src)];
  expect(linked).toHaveLength(2);
  expect(icons.length).toBeGreaterThan(linked.length);
  for (const icon of icons) {
    const res = await request.get(`/${icon}`);
    expect(res.status(), icon).toBe(200);
    expect(res.headers()['content-type'], icon).toMatch(/^image\//);
  }
});

// The engine asks here for fonts it lacks; after an error status it would retry without end.
test('a missing fallback font answers 200', async ({ request }) => {
  expect((await request.get('/font-fallback/x.ttf')).status()).toBe(200);
});

test('a request to an outside host is refused by the policy', async ({ page, context }) => {
  await watch(context);
  const blocked = await violations(page);
  await page.goto('/');
  await ready(page);
  await page.evaluate(() => fetch('https://example.invalid/').catch(() => {}));
  await expect.poll(blocked).toContain('https://example.invalid/');
});

test('the landing breaks the policy only with the old pictures', async ({ page, context }) => {
  await watch(context);
  const blocked = await violations(page);
  await page.goto('/');
  await ready(page);
  await semantics(page);
  await expect(page.locator('flt-semantics-host').getByRole('button').first()).toBeVisible();
  // Fonts and pictures are asked for after the first frame.
  await page.waitForTimeout(5000);
  expect((await blocked()).filter((uri) => !ALLOWED.includes(uri))).toEqual([]);
});
