const { expect } = require('@playwright/test');

const APP = process.env.APP || 'http://localhost:4431';

/** globalSetup: a build made without the API_URL define would call localhost:5000 and prove nothing. */
async function checkBuild() {
  const res = await fetch(new URL('main.dart.js', APP));
  const js = res.ok ? await res.text() : '';
  if (!js.includes('https://apibits.kire.ovh')) {
    throw new Error(`Wrong build at ${APP}: main.dart.js (HTTP ${res.status}) has no https://apibits.kire.ovh. ` +
      'Build with --dart-define=API_URL=https://apibits.kire.ovh.');
  }
}

/** Waits until the page's loader is gone. */
async function ready(page) {
  await expect(page.locator('#loading')).toHaveCount(0, { timeout: 90000 });
}

/**
 * Lets the app's own origin through and aborts every other request. Returns live lists:
 * `outside` (any other host) and `api` (any path with /api/, on any host).
 * With the content policy on, a request it refuses may or may not be reported here, so the
 * demo specs run with `bypassCSP: true`.
 */
async function watch(context) {
  const own = new URL(APP).host;
  const outside = [];
  const api = [];
  context.on('request', (request) => {
    const url = new URL(request.url());
    if (!url.protocol.startsWith('http')) return;
    if (url.host !== own) outside.push(url.href);
    if (url.pathname.includes('/api/')) api.push(url.href);
  });
  await context.route(/^https?:/, (route) =>
    new URL(route.request().url()).host === own ? route.continue() : route.abort());
  return { outside, api };
}

/** Turns Flutter's semantics tree on for the old screens; does nothing once the app has done so itself. */
async function semantics(page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.or(page.locator('flt-semantics-host flt-semantics')).first().waitFor({ state: 'attached' });
  if (await placeholder.count()) await placeholder.dispatchEvent('click');
}

/** Enters the demo as [role] ('patient' or 'doctor') using the current landing/auth buttons. */
async function enterDemo(page, role) {
  await page.goto('/');
  await ready(page);
  await semantics(page);
  await page.locator('flt-semantics-host').getByRole('button', { name: "ENTRA A L'APP" }).click();
  const buttonName = role === 'doctor' ? 'DEMO METGE' : 'DEMO PACIENT';
  const button = page.locator('flt-semantics-host').getByRole('button', { name: buttonName });
  await expect(button).toBeVisible();
  await button.click();
}

module.exports = Object.assign(checkBuild, { APP, ready, watch, semantics, enterDemo });
