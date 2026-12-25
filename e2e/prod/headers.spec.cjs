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
