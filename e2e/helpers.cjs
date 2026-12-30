const { expect } = require('@playwright/test');

const APP = process.env.APP || 'http://localhost:4431';

/**
 * Verifies the served build at [APP] before running a Playwright project:
 * - catches network/connection errors when nothing is served
 * - requires the production API origin define (API_URL=https://apibits.kire.ovh)
 * - checks whether `ns-qa-marker` matches [expectQa] (`false` for prod, `true` for qa)
 */
async function checkBuild({ expectQa } = {}) {
  let res;
  try {
    res = await fetch(new URL('main.dart.js', APP));
  } catch (error) {
    throw new Error(
      `Cannot reach ${APP}: nothing is served there (${error.message}). ` +
        'Start the server first (for example, dev.sh serve).'
    );
  }
  const js = res.ok ? await res.text() : '';
  if (!js.includes('https://apibits.kire.ovh')) {
    throw new Error(
      `Wrong build at ${APP}: main.dart.js (HTTP ${res.status}) has no https://apibits.kire.ovh. ` +
        'Build with --dart-define=API_URL=https://apibits.kire.ovh.'
    );
  }
  const hasQa = js.includes('ns-qa-marker');
  if (expectQa === false && hasQa) {
    throw new Error(
      `Wrong build for prod at ${APP}: main.dart.js contains ns-qa-marker (QA build). ` +
        'Rebuild without --dart-define=QA=true.'
    );
  }
  if (expectQa === true && !hasQa) {
    throw new Error(
      `Wrong build for qa at ${APP}: main.dart.js has no ns-qa-marker (production build). ` +
        'Rebuild with --dart-define=QA=true --dart-define=DEMO_NOW=2025-12-22T12:00.'
    );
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

module.exports = { APP, checkBuild, ready, watch, semantics, enterDemo };
