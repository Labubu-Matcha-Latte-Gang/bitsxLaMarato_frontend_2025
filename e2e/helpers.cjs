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
 * Lets the app's own origin through and aborts every other request, and every
 * path under /api on any host: nginx answers an unknown path of the own origin
 * with index.html and 200, which would hide such a request. A WebSocket is never
 * connected. Returns live lists: `outside` (any other host), `api` (any path
 * under /api) and `sockets`.
 * With the content policy on, a request it refuses may or may not be reported
 * here, so the demo specs run with `bypassCSP: true`, which cannot hide one.
 */
async function watch(context) {
  const own = new URL(APP).host;
  const outside = [];
  const api = [];
  const sockets = [];
  context.on('request', (request) => {
    const url = new URL(request.url());
    if (!url.protocol.startsWith('http')) return;
    if (url.host !== own) outside.push(url.href);
    if (url.pathname.startsWith('/api')) api.push(url.href);
  });
  await context.route(/^https?:/, (route) =>
    new URL(route.request().url()).host === own ? route.continue() : route.abort());
  await context.route((url) => url.pathname.startsWith('/api'), (route) => route.abort());
  // Not connected to its server, so nothing leaves.
  await context.routeWebSocket(/.*/, (socket) => { sockets.push(socket.url()); });
  return { outside, api, sockets };
}

/** For the demo specs: no name but this machine's resolves, whatever escapes the routes above. */
const NO_OUTSIDE_HOSTS = { args: ['--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE localhost, EXCLUDE 127.0.0.1'] };

/**
 * [watch], plus everything else a demo must not do. The page reports through a
 * binding, so the lists outlive reloads:
 * - `sent`: a request that is not GET or HEAD, to any host
 * - `beacons`, `workers`, `mic`: sendBeacon; Worker, SharedWorker, a service
 *   worker, RTCPeerConnection or WebTransport; a microphone or screen asked for
 * - `opened`: window.open, which is recorded and not followed; `popups`: a new page
 * - `writes`: a storage write beyond the theme, the language and the demo's flag
 * - `downloads`
 */
async function watchDemo(context) {
  const seen = await watch(context);
  for (const list of ['sent', 'beacons', 'workers', 'mic', 'opened', 'popups', 'writes', 'downloads']) seen[list] = [];
  context.on('request', (request) => {
    if (!['GET', 'HEAD'].includes(request.method())) seen.sent.push(`${request.method()} ${request.url()}`);
  });
  context.on('serviceworker', (worker) => seen.workers.push(worker.url()));
  const follow = (page) => {
    page.on('worker', (worker) => seen.workers.push(worker.url()));
    page.on('download', (download) => seen.downloads.push(download.url()));
    page.on('popup', (popup) => seen.popups.push(popup.url()));
  };
  context.pages().forEach(follow);
  context.on('page', follow);
  await context.exposeBinding('__seen', (_, list, what) => { seen[list].push(what); });
  await context.addInitScript(() => {
    const tell = (list, what) => window.__seen(list, String(what));
    const wrap = (object, name, before) => {
      const real = object && object[name];
      if (!real) return;
      object[name] = function (...args) {
        before(...args);
        return new.target ? Reflect.construct(real, args) : real.apply(this, args);
      };
    };
    wrap(Navigator.prototype, 'sendBeacon', (url) => tell('beacons', url));
    for (const name of ['Worker', 'SharedWorker', 'RTCPeerConnection', 'WebTransport']) {
      wrap(window, name, (url) => tell('workers', `${name} ${url}`));
    }
    wrap(window.ServiceWorkerContainer?.prototype, 'register', (url) => tell('workers', `register ${url}`));
    for (const name of ['getUserMedia', 'getDisplayMedia']) {
      if (window.MediaDevices) {
        MediaDevices.prototype[name] = () => {
          tell('mic', name);
          return Promise.reject(new DOMException('The demo asked for it', 'NotAllowedError'));
        };
      }
    }
    window.open = (url) => { tell('opened', url); return null; };
    for (const name of ['setItem', 'removeItem', 'clear']) {
      const real = Storage.prototype[name];
      Storage.prototype[name] = function (...args) {
        const allowed = this === sessionStorage ? ['ns.demo'] : ['flutter.theme_mode', 'flutter.language'];
        if (!allowed.includes(args[0])) tell('writes', `${name} ${args[0]}`);
        return real.apply(this, args);
      };
    }
  });
  return seen;
}

/** Nothing left the app and nothing was kept, but for [opened] addresses. */
async function expectIsolated(page, seen, { opened = [] } = {}) {
  // What is asked for late counts too.
  await page.waitForTimeout(2000);
  const { opened: asked, ...rest } = seen;
  expect(asked).toEqual(opened);
  expect(rest).toEqual(Object.fromEntries(Object.keys(rest).map((list) => [list, []])));
  expect(await page.context().cookies()).toEqual([]);
  const kept = await page.evaluate(async () => ({
    cookie: document.cookie,
    local: Object.keys(localStorage).filter((key) => !['flutter.theme_mode', 'flutter.language'].includes(key)),
    session: Object.keys(sessionStorage).filter((key) => key !== 'ns.demo'),
    databases: (await indexedDB.databases()).map((db) => db.name),
  }));
  expect(kept).toEqual({ cookie: '', local: [], session: [], databases: [] });
}

/** Turns Flutter's semantics tree on for the old screens; does nothing once the app has done so itself. */
async function semantics(page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  await placeholder.or(page.locator('flt-semantics-host flt-semantics')).first().waitFor({ state: 'attached' });
  if (await placeholder.count()) await placeholder.dispatchEvent('click');
}

/** Enters the demo as [role] ('patient' or 'doctor') using the demo buttons on /auth. */
async function enterDemo(page, role) {
  await page.goto('/#/auth');
  await ready(page);
  await semantics(page);
  const buttonName = role === 'doctor' ? 'Demo doctor' : 'Demo pacient';
  // The landing has this button twice, at the top and at the end, and it can
  // still be on the tree beside /auth's while the page changes.
  const button = page.locator('flt-semantics-host').getByRole('button', { name: buttonName }).first();
  await expect(button).toBeVisible();
  await button.click();
}

// The app's semantics tree: what is on it, typing into it and playing its games.
const app = (page) => page.locator('flt-semantics-host');
const button = (page, name) => app(page).getByRole('button', { name, exact: true });
const link = (page, name) => app(page).getByRole('link', { name, exact: true });
const says = (page, text) => app(page).getByText(text).or(app(page).getByLabel(text)).first();
const hash = (page) => expect.poll(() => new URL(page.url()).hash);

/** Opens an address of the app, as typing it would. */
async function open(page, address) {
  await page.goto(address);
  await ready(page);
  await semantics(page);
}

/** Loads the site anew, as a visitor who comes back does. */
async function comeBack(page, address = '/') {
  await page.goto('about:blank');
  await open(page, address);
}

async function fill(page, name, value) {
  const box = app(page).getByRole('textbox', { name, exact: name === 'Nom' });
  // Flutter puts its own field in place after the click: what is typed before
  // that is lost.
  await expect(async () => {
    await box.click();
    await expect(box).toBeFocused({ timeout: 1000 });
    await page.waitForTimeout(150);
    await box.fill(value);
    await page.waitForTimeout(150);
    await expect(box).toHaveValue(value, { timeout: 1000 });
  }).toPass();
}

/** Everything a screen reader is told. */
const screenText = (page) => app(page).evaluate((host) => [
  host.innerText,
  ...[...host.querySelectorAll('[aria-label]')].map((e) => e.getAttribute('aria-label')),
].join('\n'));

async function playMemory(page) {
  const card = (i) => app(page).getByRole('button', { name: new RegExp(`^Carta ${i}, `) });
  const name = (i) => card(i).evaluate((e) => (e.getAttribute('aria-label') || e.textContent).replace(/^Carta \d+, /, ''));
  const places = new Map();
  await expect(card(30)).toBeVisible();
  for (let i = 1; i <= 30; i += 2) {
    for (const n of [i, i + 1]) {
      await card(n).click();
      await expect.poll(() => name(n)).not.toBe('tapada');
      const face = (await name(n)).replace(', parella trobada', '');
      places.set(face, [...(places.get(face) ?? []), n]);
    }
    // A wrong pair turns back by itself.
    await expect.poll(async () => `${await name(i)}|${await name(i + 1)}`)
      .toMatch(/^tapada\|tapada$|parella trobada\|.*parella trobada$/);
  }
  expect(places.size).toBe(15);
  for (const [first, second] of places.values()) {
    if ((await name(first)) !== 'tapada') continue;
    await card(first).click();
    await card(second).click();
    await expect.poll(() => name(second)).toContain('parella trobada');
  }
}

const SUDOKU = '694175823357248169812369754135627948946813275728594631269451387581736492473982516';

async function playSudoku(page, solution = SUDOKU) {
  await expect(button(page, 'Comprova')).toBeVisible();
  // The arrows stop at the first cell; a digit on a given changes nothing.
  for (let i = 0; i < 81; i++) await page.keyboard.press('ArrowLeft');
  for (const digit of solution) {
    await page.keyboard.press(digit);
    await page.keyboard.press('ArrowRight');
  }
  await button(page, 'Comprova').click();
}

// Right or wrong, six rows end the game.
/**
 * Six guesses of a word that is never the secret, so the game is always lost: a
 * win shows its result in the middle of the typing, and the next Enter presses
 * it. Each guess is repeated until its row is marked, as Enter does nothing
 * before the word lists are read.
 */
async function playWordle(page) {
  await button(page, 'Comença').click();
  await expect(button(page, 'Comença')).toHaveCount(0);
  for (let row = 1; row <= 6; row++) {
    const marked = app(page).getByRole('img', { name: new RegExp(`^Intent ${row}: .*(lloc|no hi és)`) });
    await expect(async () => {
      for (const letter of 'CASAL') await page.keyboard.press(`Key${letter}`);
      await page.keyboard.press('Enter');
      await expect(marked).toBeVisible({ timeout: 2000 });
    }).toPass();
  }
}

async function playSorting(page, cards = 18) {
  await button(page, 'Comença').click();
  const target = button(page, 'Triangle, vermell, 1 símbol');
  for (let card = 0; card < cards; card++) await target.click();
}

async function playStroop(page) {
  await button(page, 'Comença').click();
  for (let item = 0; item < 20; item++) await button(page, 'Vermell').click();
}

module.exports = {
  APP, checkBuild, ready, watch, watchDemo, expectIsolated, NO_OUTSIDE_HOSTS, semantics, enterDemo,
  app, button, link, says, hash, open, comeBack, fill, screenText, playMemory, playSudoku, playWordle, playSorting, playStroop,
};
