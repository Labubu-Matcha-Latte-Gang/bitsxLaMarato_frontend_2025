// The demo calls nothing (plan 3.4, T47): every route and action of both roles,
// on the production build, with every other host and every path under /api
// refused. `watchDemo` in ../helpers.cjs says how each kind of request is seen.
const fs = require('node:fs');
const path = require('node:path');
const base = require('@playwright/test');
const states = require('../states.cjs');
const {
  APP, watchDemo, expectIsolated, NO_OUTSIDE_HOSTS, enterDemo, app, button, link, says, hash, open, comeBack,
  fill, playMemory, playSudoku, playWordle, playSorting, playStroop,
} = require('../helpers.cjs');

const { expect } = base;
const test = base.test.extend({
  seen: [async ({ context, page }, use) => {
    const seen = await watchDemo(context);
    seen.errors = [];
    page.on('pageerror', (error) => seen.errors.push(error.message));
    await use(seen);
    // What a test itself made the app open is set apart.
    const { expected = [], ...lists } = seen;
    await expectIsolated(page, lists, { opened: expected });
  }, { auto: true }],
});

// With the policy on, a forbidden request would be stopped before Playwright
// sees it. A service worker is allowed, so that registering one is not silent.
test.use({ bypassCSP: true, serviceWorkers: 'allow', launchOptions: NO_OUTSIDE_HOSTS });
test.describe.configure({ mode: 'parallel' });
test.setTimeout(600000);

const DESKTOP = { viewport: { width: 1440, height: 900 }, isMobile: false, hasTouch: false };
const STRIP = 'Mode demo: dades de mostra, no es crida cap servei extern.';
const SENT = 'Els resultats s’han registrat correctament.';
const STORED = 'Resultats enviats automàticament.';
const TRANSCRIBE = 'Quan acabis, prem el botó per enviar.';
// Letters and signs the app's own font lacks, among others.
const ODD = 'Àç€ ŀ Ω Ж 中文 ع 🙂';

const click = (page, name) => button(page, name).click();
const pressed = (page, name) => app(page).getByRole('button', { name }).first().click();
// Chips, filters and the catalogue's two lists are switches to a screen reader.
const toggle = (page, name) => app(page).getByRole('switch', { name }).click();
// The landing's page for "/" may be written with no hash at all.
const at = (page, address) => hash(page).toMatch(address === '/' ? /^(#\/)?$/ : new RegExp(`^#${address.replace('?', '\\?')}$`));

/** What is on every state: its heading, one piece of its data and no error box. */
async function state(page, heading, data, { demo = true } = {}) {
  if (heading) await expect(app(page).getByRole('heading', { name: heading }).first()).toBeVisible();
  for (const sample of [data].flat()) await expect(says(page, sample)).toBeVisible();
  await expect(app(page).getByRole('button', { name: /Torna-ho a provar/ })).toHaveCount(0);
  if (demo) {
    await expect(says(page, STRIP)).toBeVisible();
    await expect(button(page, 'Surt de la demo')).toBeVisible();
  }
}

/** Types [value] into a field found by [box], and waits until it is there. */
async function type(page, box, value, kept = value) {
  await expect(async () => {
    await box.click();
    await expect(box).toBeFocused({ timeout: 1000 });
    await page.waitForTimeout(150);
    await box.fill(value);
    await page.waitForTimeout(150);
    await expect(box).toHaveValue(kept, { timeout: 1000 });
  }).toPass();
}

/**
 * Types a search over the one before, with keys, and waits for its [effect].
 * Not `fill('')`: in an empty field that is an input no keyboard makes.
 */
async function search(page, value, effect) {
  const box = app(page).getByRole('textbox').first();
  await box.click();
  await expect(box).toBeFocused();
  await page.waitForTimeout(500);
  await page.keyboard.press('ControlOrMeta+a');
  await page.keyboard.press('Delete');
  await page.keyboard.type(value, { delay: 60 });
  await expect(box).toHaveValue(value);
  await expect(effect).toBeVisible();
}

// ---------------------------------------------------------------- the routes

const patientKeys = { '08a865c2': 'Demo Pacient', '6c160bdb': 'Maria Exemple', '7320f837': 'Joan Mostra', '7bb2eb15': 'Pere Fictici' };

// [role, address, heading, data] of every route of plan 1.3; the games once
// for each level that differs in its code.
const ROUTES = [
  [null, '/', /Quan costa seguir el fil/, 'Demo pacient'],
  [null, '/boira', /La boira mental/, /Entre el 15% i el 50%/],
  [null, '/parla', /Què mesurem en la parla/, 'Frase d’exemple.'],
  [null, '/com', /Com funciona/, 'El pacient parla'],
  [null, '/equip', /L’equip/, 'Erik Batiste'],
  [null, '/auth', /Benvingut de nou/, 'Demo pacient'],
  [null, '/auth/register', /Crea un compte/, 'Soc pacient'],
  ['patient', '/patient', /Hola, Demo/, 'Prem per començar'],
  ['patient', '/diary', /Diari personal/, 'Prem per començar'],
  ['patient', '/recommended', /Activitat recomanada/, 'Comença l’activitat'],
  ['patient', '/superat', /Supera’t/, 'Recomanació de mostra, escrita per a la demo.'],
  ['patient', '/activities', /Activitats/, /^Memory/],
  ['patient', '/tests', /Tests/, /Stroop Test/],
  ['patient', '/activities/memory-animals', /Memory Animals/, 'Carta 1, tapada'],
  ['patient', '/activities/memory-monuments', /Memory Monuments/, 'Carta 1, tapada'],
  ...['easy', 'med', 'hard'].map((level) => ['patient', `/activities/sudoku?level=${level}`, /Sudoku/, 'Comprova']),
  ...['easy', 'med', 'hard'].map((level) => ['patient', `/activities/wordle?level=${level}`, /Wordle/, 'Comença']),
  ...['guided', 'std', 'flex'].map((level) => ['patient', `/activities/sorting?level=${level}`, /Sorting/, 'Comença']),
  ['patient', '/tests/stroop', /Test de Stroop/, 'Comença'],
  ['patient', '/qr', /Informe mèdic/, 'Genera el QR'],
  ['doctor', '/doctor', /Els meus pacients/, 'Maria Exemple'],
  ...Object.entries(patientKeys).map(([key, name]) => ['doctor', `/doctor/patient?p=${key}`, null, name]),
];

const pathOf = (address) => address.split('?')[0];

// The rows of e2e/states.cjs that a visitor reaches: by address or by clicks.
// The patient page's rows are the doctor's "patient..." or "detail..." ones.
const ROWS = states.filter((row) => !row.app.includes('qa='))
  .map((row) => (row.role === 'doctor' ? { ...row, name: row.name.replace(/^detail/, 'patient') } : row));

base.test('every route of the app has a row in states.cjs and is walked here', async () => {
  const source = fs.readFileSync(path.join(__dirname, '../../lib/routing/routes.dart'), 'utf8');
  const paths = ['_landingPaths', '_publicPaths', '_patientPaths', '_doctorPaths'].flatMap((name) => {
    const set = source.match(new RegExp(`const ${name} = \\{([^}]*)\\}`))[1];
    return [...set.matchAll(/'([^']+)'/g)].map((m) => m[1]);
  });
  expect(paths.length).toBe(22);
  const rows = new Set(ROWS.map((row) => pathOf(row.app)));
  const walked = new Set(ROUTES.map(([, address]) => pathOf(address)));
  expect(paths.filter((p) => !rows.has(p))).toEqual([]);
  expect(paths.filter((p) => !walked.has(p))).toEqual([]);
});

// Without this an empty list proves nothing: each kind of request is made from
// the page and has to be seen.
base.test('the watch sees every kind of request a demo could make', async ({ context, page }) => {
  const seen = await watchDemo(context);
  await enterDemo(page, 'patient');
  await expect(button(page, 'Prem per començar')).toBeVisible();
  await expectIsolated(page, seen);
  await page.evaluate(async () => {
    const out = 'https://example.invalid';
    const quiet = (what) => { try { const p = what(); p?.catch?.(() => {}); } catch (_) {} };
    quiet(() => fetch(`${out}/fetch`));
    quiet(() => { const xhr = new XMLHttpRequest(); xhr.open('GET', `${out}/xhr`); xhr.send(); });
    quiet(() => { new Image().src = `${out}/image`; });
    quiet(() => navigator.sendBeacon(`${out}/beacon`, 'x'));
    quiet(() => { new WebSocket('wss://example.invalid/socket'); });
    const script = URL.createObjectURL(new Blob([`fetch('${out}/worker').catch(() => {})`]));
    quiet(() => { new Worker(script); });
    quiet(() => { new SharedWorker(script); });
    quiet(() => navigator.serviceWorker.register('/no-such-worker.js'));
    quiet(() => fetch('/api/v1/own-origin'));
    quiet(() => fetch('https://apibits.kire.ovh/api/v1/api-origin'));
    quiet(() => fetch('/', { method: 'POST', body: 'x' }));
    quiet(() => navigator.mediaDevices.getUserMedia({ audio: true }));
    quiet(() => { window.open(`${out}/window`); });
    localStorage.setItem('stray', 'x');
    sessionStorage.setItem('stray', 'x');
    document.cookie = 'stray=x';
    await new Promise((done) => setTimeout(done, 2000));
  });
  const outside = (what) => `https://example.invalid/${what}`;
  await expect.poll(() => seen.outside).toEqual(expect.arrayContaining(
    ['fetch', 'xhr', 'image', 'beacon', 'worker'].map(outside)));
  expect(seen.outside).toContain('https://apibits.kire.ovh/api/v1/api-origin');
  expect(seen.api).toEqual(expect.arrayContaining(
    [`${APP}/api/v1/own-origin`, 'https://apibits.kire.ovh/api/v1/api-origin']));
  expect(seen.sockets).toEqual(['wss://example.invalid/socket']);
  expect(seen.beacons).toEqual([outside('beacon')]);
  expect(seen.workers.join()).toMatch(/Worker blob:.*SharedWorker blob:.*register \/no-such-worker\.js/);
  expect(seen.sent).toContain(`POST ${APP}/`);
  expect(seen.mic).toEqual(['getUserMedia']);
  expect(seen.opened).toEqual([outside('window')]);
  expect(seen.writes).toEqual(['setItem stray', 'setItem stray']);
  expect((await context.cookies()).map((c) => c.name)).toEqual(['stray']);
});

// ------------------------------------------- direct address and reload, all routes

for (const role of [null, 'patient', 'doctor']) {
  test.describe(`${role ?? 'public'} routes`, () => {
    if (role === 'doctor') test.use(DESKTOP);

    test(`each ${role ?? 'public'} route opens from its address and survives a reload`, async ({ page }) => {
      if (role) {
        await enterDemo(page, role);
        await hash(page).toBe(role === 'doctor' ? '#/doctor' : '#/patient');
      }
      for (const [, address, heading, data] of ROUTES.filter(([who]) => who === role)) {
        await test.step(address, async () => {
          await comeBack(page, `/#${address}`);
          await at(page, address);
          await state(page, heading, data, { demo: !!role });
          await page.reload();
          await open(page, page.url());
          await at(page, address);
          await state(page, heading, data, { demo: !!role });
        });
      }
    });
  });
}

// ---------------------------------------------------------- the rows of states.cjs

// What a row's clicks leave on the screen.
const AFTER = {
  'landing/com/juga': 'Juga',
  'landing/com/diari': 'Ho explica al diari',
  'landing/com/canvi': 'El metge veu el canvi',
  'landing/metrics': ['Les nou mètriques', 'Coherència Semàntica'],
  'landing/technologies': ['Flutter', 'Gemini'],
  'landing/member': 'Backend & Full Stack',
  'auth/error': 'Escriu un email vàlid, com nom@exemple.cat.',
  'auth/details': 'Registre de pacient',
  'd-out': 'Vols tancar la sessió?',
  'd-more': 'Més opcions',
  'catalogue/family': /Memory Animals/,
  'catalogue/unavailable': /no està disponible a la demo/,
  qr: 'Codi de mostra. No conté dades reals.',
  'doctor/look': /Per revisar/,
  'doctor/search': 'Anna Prova',
  'doctor/nomatch': 'Cap pacient coincideix amb la cerca',
  'doctor/compare': 'Compara',
  'doctor/dialog': 'Comparativa de pacients',
  'patient/pointer': 'Demo Pacient',
  'patient/table': 'Puntuacions per setmana',
  'patient/speed': 'Evolució de velocitat',
  'patient/speed-table': 'Segons per completar, per setmana',
  'patient/nodata': 'Encara no hi ha dades',
  'patient/report': ['Informe de Demo Pacient', 'Interpretació generada per IA'],
  'patient/qr': ['Codi QR de l’informe', 'Codi de mostra. No conté dades reals.'],
  ...Object.fromEntries(Object.entries({
    speech: 'Evolució de les mètriques de la parla',
    answers: 'Respostes de preguntes',
    results: 'Puntuació mitjana per àmbit',
  }).flatMap(([tab, text]) => ['', '-maria', '-joan', '-pere'].map((who) => [`patient/${tab}${who}`, text]))),
};

// A dialog hides the page behind it, its heading and strip too.
const DIALOGS = /^(landing\/(metrics|technologies|member)|d-out|d-more|catalogue\/(family|unavailable)|doctor\/dialog|patient\/(report|qr))$/;

async function runSteps(page, row, width) {
  for (const step of row.steps ?? []) {
    if (step.minWidth > width || step.maxWidth < width) continue;
    if (step.action === 'wait') {
      await page.waitForTimeout(step.ms);
      continue;
    }
    // Flutter has no tab role (plan 3.12).
    const role = step.role === 'tab' ? 'button' : step.role ?? 'button';
    const found = step.label ? app(page).getByLabel(step.label)
      : app(page).getByRole(role, step.name ? { name: step.name } : {});
    if (step.action === 'fill') await type(page, found.first(), step.value);
    else if (step.action === 'hover') {
      const box = await found.first().boundingBox();
      await page.mouse.move(box.x + box.width * step.at, box.y + box.height / 2);
    } else await found.first().click();
  }
}

const GROUPS = {
  landing: (row) => row.name.startsWith('landing') || row.name.startsWith('auth'),
  'patient screens': (row) => row.role === 'patient' && !/^\/(activities\/|tests\/)/.test(row.app),
  'patient games': (row) => row.role === 'patient' && /^\/(activities\/|tests\/)/.test(row.app),
  'doctor list': (row) => row.role === 'doctor' && row.name.startsWith('doctor'),
  'patient page': (row) => row.role === 'doctor' && row.name.startsWith('patient'),
};

base.test('every reachable row of states.cjs is in a group below', async () => {
  const groups = Object.values(GROUPS);
  expect(ROWS.filter((row) => groups.filter((in_) => in_(row)).length !== 1).map((row) => row.name)).toEqual([]);
});

for (const [group, belongs] of Object.entries(GROUPS)) {
  const rows = ROWS.filter(belongs);
  const role = rows[0].role;
  test.describe(`states: ${group}`, () => {
    if (role === 'doctor') test.use(DESKTOP);

    test(`states.cjs: ${group}`, async ({ page }) => {
      if (role) {
        await enterDemo(page, role);
        await hash(page).toBe(role === 'doctor' ? '#/doctor' : '#/patient');
      }
      const { width } = page.viewportSize();
      for (const row of rows) {
        await test.step(row.name, async () => {
          if (row.sizes && !row.sizes.some((size) => size.startsWith(`${width}x`))) return;
          await comeBack(page, `/#${row.app}`);
          const [, , heading, data] = ROUTES.find(([, address]) => address === row.app)
            ?? ROUTES.find(([, address]) => pathOf(address) === pathOf(row.app));
          await state(page, heading, data, { demo: !!row.role });
          if (!row.steps?.length) return;
          await runSteps(page, row, width);
          const after = AFTER[row.name];
          expect(after, `no expectation for ${row.name}`).toBeTruthy();
          await state(page, null, after, { demo: !!row.role && !DIALOGS.test(row.name) });
        });
      }
    });
  });
}

// ---------------------------------------------------------- the patient's actions

/** Records an answer to the end: the button has to be there after ten seconds. */
async function record(page, done) {
  await click(page, 'Prem per començar');
  await expect(says(page, TRANSCRIBE)).toBeVisible();
  await click(page, 'Atura i envia');
  await state(page, done, 'Resposta de mostra. A la demo no es grava la teva veu.');
}

/** An entry of the shell: on a narrow screen three of them are behind "Més". */
async function go(page, name) {
  if (page.viewportSize().width < 840 && ['Recomanades', 'Tests', 'Supera’t'].includes(name)) {
    await pressed(page, /^Més(, pàgina actual)?$/);
    await expect(says(page, 'Més opcions')).toBeVisible();
  }
  // The page one is on says so in its name.
  await pressed(page, new RegExp(`^${name}(, pàgina actual)?$`));
}

for (const [device, use] of [['phone', {}], ['desktop', DESKTOP]]) {
  test.describe(`on a ${device}`, () => {
    test.use(use);

    test(`${device}: the patient records, keeps the diary and walks the shell`, async ({ page }) => {
      await enterDemo(page, 'patient');
      await state(page, /Hola, Demo/, 'Prem per començar');
      await record(page, /Resposta enregistrada!/);
      await click(page, 'Veure les activitats');
      await hash(page).toBe('#/activities');
      await state(page, /Activitats/, /^Memory/);

      await go(page, 'Diari');
      await state(page, /Diari personal/, 'Prem per començar');
      await record(page, /Gravació completada!/);
      await click(page, 'Tanca');
      await hash(page).toBe('#/patient');

      await go(page, 'Recomanades');
      await state(page, /Activitat recomanada/, 'Comença l’activitat');
      await click(page, 'Comença l’activitat');
      await hash(page).not.toBe('#/recommended');
      // Back from whichever activity the demo recommends.
      await page.goBack();
      await state(page, /Activitat recomanada/, 'Totes les activitats');
      await click(page, 'Totes les activitats');
      await hash(page).toBe('#/activities');

      await go(page, 'Supera’t');
      await state(page, /Supera’t/, 'El teu repte');
      await click(page, 'Gira la targeta');
      await state(page, null, ['Per què', 'Mètriques millorades']);
      await click(page, 'Torna al repte');
      await state(page, null, 'El teu repte');

      for (const [name, address, data] of [
        ['Tests', '#/tests', /Stroop Test/], ['Informe', '#/qr', 'Genera el QR'],
        ['Activitats', '#/activities', /^Memory/], ['Avui', '#/patient', 'Prem per començar'],
      ]) {
        await go(page, name);
        await hash(page).toBe(address);
        await state(page, null, data);
      }
      if (device === 'desktop') {
        await go(page, 'Diari');
        await click(page, 'NeuroSight, inici');
        await hash(page).toBe('#/patient');
      } else {
        await pressed(page, /^Més$/);
        await click(page, 'Tanca');
      }

      // The theme, twice: the choice is the one thing the demo keeps.
      for (let i = 0; i < 2; i++) await click(page, 'Canvia entre tema clar i fosc');
      await state(page, /Hola, Demo/, 'Prem per començar');

      // Leaving is asked first; saying no stays.
      if (device === 'phone') await pressed(page, /^Més$/);
      await click(page, 'Tanca la sessió');
      await expect(says(page, 'Vols tancar la sessió?')).toBeVisible();
      await click(page, 'Cancel·la');
      await state(page, /Hola, Demo/, 'Prem per començar');
      if (device === 'phone') await pressed(page, /^Més$/);
      await click(page, 'Tanca la sessió');
      await button(page, 'Tanca la sessió').last().click();
      await expectLeft(page);
    });
  });
}

test('the patient searches, filters and opens every entry of the catalogue', async ({ page }) => {
  await enterDemo(page, 'patient');
  await comeBack(page, '/#/activities');
  const none = says(page, 'Cap activitat coincideix amb la cerca');
  await search(page, ODD, none);
  await state(page, /Activitats/, 'Cap activitat coincideix amb la cerca');
  await click(page, 'Mostra-les totes');
  await search(page, 'memory', button(page, 'Memory Animals. Troba les parelles d’animals girant les cartes. Dificultat 2'));
  await comeBack(page, '/#/activities');
  const chips = app(page).getByRole('group', { name: 'Tipus d’activitat' }).getByRole('switch');
  await search(page, 'o', chips.first());
  const kinds = await chips.count();
  expect(kinds).toBeGreaterThan(2);
  for (let i = kinds - 1; i >= 0; i--) await chips.nth(i).click();

  // Every family and every entry in it opens its activity.
  const opened = new Set();
  for (const family of ['Memory', 'Wordle', 'Sorting', 'Sudoku']) {
    for (let i = 0; ; i++) {
      await comeBack(page, '/#/activities');
      await pressed(page, new RegExp(`^${family}`));
      const entries = app(page).getByRole('button', { name: /(Dificultat|Fàcil|Mitjana|Difícil)/ });
      await expect(entries.first()).toBeVisible();
      const count = await entries.count();
      await entries.nth(i).click();
      await hash(page).not.toBe('#/activities');
      opened.add(new URL(page.url()).hash);
      await state(page, new RegExp(family), family === 'Memory' ? 'Carta 1, tapada' : family === 'Sudoku' ? 'Comprova' : 'Comença');
      if (i === count - 1) break;
    }
  }
  expect([...opened].sort()).toEqual(ROUTES.filter(([, a]) => a.startsWith('/activities/'))
    .map(([, a]) => `#${a}`).sort());

  // The tests: five of the design are not in the demo.
  await comeBack(page, '/#/activities');
  await toggle(page, 'Tests');
  await hash(page).toBe('#/tests');
  await search(page, ODD, none);
  await click(page, 'Mostra-les totes');
  const missing = ['Memoritzar seqüències', 'Suma ràpida', 'Fluïdesa alternant', 'Troba l’intrús', 'Planifica la ruta'];
  for (const name of missing) {
    await pressed(page, new RegExp(name));
    await expect(says(page, /no està disponible a la demo/)).toBeVisible();
    await click(page, 'Tanca');
    await state(page, /Tests/, /Stroop Test/);
  }
  await pressed(page, new RegExp(missing[0]));
  await click(page, 'Obre el Stroop Test');
  await hash(page).toBe('#/tests/stroop');
  await state(page, /Test de Stroop/, 'Comença');
  await click(page, 'Surt');
  await hash(page).toBe('#/tests');
  await pressed(page, /Stroop Test/);
  await hash(page).toBe('#/tests/stroop');
  await page.goBack();
  await toggle(page, 'Activitats');
  await hash(page).toBe('#/activities');
});

// Flutter's web engine makes a new DOM element for a node that becomes
// scrollable or stops being it, which blurs the field in it: see
// lib/widgets/steady_scroll.dart.
for (const [role, address, text] of [
  ['patient', '/#/activities', 'memory'],
  ['patient', '/#/tests', 'stroop'],
  ['doctor', '/#/doctor', 'anna'],
]) {
  for (const [width, height] of [[390, 844], [1440, 900], [1366, 650]]) {
    test(`typing in the search of ${address} keeps the keyboard at ${width}x${height}`, async ({ page }) => {
      await page.setViewportSize({ width, height });
      await enterDemo(page, role);
      await comeBack(page, address);
      const box = app(page).getByRole('textbox').first();
      await box.click();
      await expect(box).toBeFocused();
      await page.waitForTimeout(500);
      await page.keyboard.type(text, { delay: 150 });
      await expect(box).toHaveValue(text, { timeout: 5000 });
      for (let i = 0; i < text.length; i++) await page.keyboard.press('Backspace', { delay: 100 });
      await expect(box).toHaveValue('');
      await expect(box).toBeFocused();
    });
  }
}

// As when a phone's keyboard opens over the page and closes again.
test('a field keeps the keyboard when the window gets lower', async ({ page }) => {
  await comeBack(page, '/#/auth');
  const box = app(page).getByRole('textbox').first();
  await page.setViewportSize({ width: 390, height: 1400 });
  await page.waitForTimeout(500);
  await box.click();
  await expect(box).toBeFocused();
  await page.waitForTimeout(300);
  await page.setViewportSize({ width: 390, height: 420 });
  await page.waitForTimeout(700);
  await page.keyboard.type('pau@', { delay: 100 });
  await page.setViewportSize({ width: 390, height: 1400 });
  await page.waitForTimeout(700);
  await page.keyboard.type('exemple.test', { delay: 100 });
  await expect(box).toHaveValue('pau@exemple.test');
});

for (const [device, use] of [['phone', {}], ['desktop', DESKTOP]]) {
  test.describe(`QR on a ${device}`, () => {
    test.use(use);

    test(`${device}: the patient makes the QR code and changes its colours`, async ({ page }) => {
      await enterDemo(page, 'patient');
      await comeBack(page, '/#/qr');
      await click(page, 'Genera el QR');
      await state(page, /Informe mèdic/, ['Codi de mostra. No conté dades reals.', 'Ensenya aquest codi al teu metge.']);
      await click(page, 'Colors');
      const swatches = app(page).getByRole('button', { name: /#[0-9A-Fa-f]{6}/ });
      await expect(swatches).toHaveCount(2);
      const hex = () => app(page).getByRole('textbox').first();
      // The fill gets too light to be read, and the way back is offered.
      await swatches.nth(0).click();
      await type(page, hex(), ODD + '#eeeeee', '#eeeeee');
      await click(page, 'Aplicar');
      await expect(says(page, /Cal més contrast/)).toBeVisible();
      await click(page, 'Torna als colors originals');
      await expect(says(page, /Es llegeix bé/)).toBeVisible();
      // Dark behind light: the other warning.
      await swatches.nth(1).click();
      await type(page, hex(), '#000000');
      await click(page, 'Aplicar');
      await swatches.nth(0).click();
      await type(page, hex(), '#ffffff');
      await click(page, 'Aplicar');
      await expect(says(page, /ha de ser més fosc/)).toBeVisible();
      await click(page, 'Torna als colors originals');
      // The sliders, and leaving the sheet without a change.
      await swatches.nth(0).click();
      const sliders = app(page).getByRole('slider');
      await expect(sliders).toHaveCount(3);
      for (let i = 0; i < 3; i++) {
        await sliders.nth(i).focus();
        await page.keyboard.press('ArrowRight');
      }
      await click(page, 'Cancel·lar');
      await click(page, 'Com fer-ho');
      await state(page, /Informe mèdic/, 'El metge l’escaneja amb el mòbil.');
    });
  });
}

// ------------------------------------------------------- the games, to their end

/** From the catalogue, as a visitor comes to a game. */
async function fromCatalogue(page, address) {
  await enterDemo(page, 'patient');
  await hash(page).toBe('#/patient');
  await comeBack(page, address.startsWith('/tests/') ? '/#/tests' : '/#/activities');
  await open(page, `/#${address}`);
}

/** The result of a game that waits for the press to be sent. */
async function sendResult(page, label) {
  await expect(button(page, label)).toBeVisible();
  await click(page, label);
  await expect(says(page, SENT)).toBeVisible();
  await hash(page).toBe('#/activities');
  await state(page, /Activitats/, /^Memory/);
}

/** Restart, where the game has it, and leave a running game. */
async function restartAndLeave(page, address, { intro = true, restart = true } = {}) {
  await open(page, `/#${address}`);
  if (intro) await click(page, 'Comença');
  if (restart) await click(page, 'Reinicia la partida');
  await click(page, 'Surt de l’activitat');
  await hash(page).toBe(address.startsWith('/tests/') ? '#/tests' : '#/activities');
}

for (const set of ['animals', 'monuments']) {
  test(`memory ${set} is played to its end`, async ({ page }) => {
    const address = `/activities/memory-${set}`;
    await fromCatalogue(page, address);
    await playMemory(page);
    await state(page, null, ['Joc completat!', 'Has trobat les 15 parelles.'], { demo: false });
    await click(page, 'Juga de nou');
    await state(page, null, 'Carta 1, tapada');
    await playMemory(page);
    await sendResult(page, 'Envia els resultats');
    await restartAndLeave(page, address, { intro: false });
  });
}

const sudokuSource = fs.readFileSync(
  path.join(__dirname, '../../lib/features/screens/activities/games/sudoku_puzzles.dart'), 'utf8');

for (const level of ['easy', 'med', 'hard']) {
  test(`sudoku ${level} is played to its end`, async ({ page }) => {
    const address = `/activities/sudoku?level=${level}`;
    const solution = sudokuSource.split(`'${level}': SudokuPuzzle(`)[1].match(/solution:\s*'(\d{81})'/)[1];
    await fromCatalogue(page, address);
    // Unfinished first: the check says so.
    await click(page, 'Comprova');
    await expect(says(page, 'Encara no')).toBeVisible();
    await click(page, 'Continua');
    await app(page).getByRole('button', { name: /^Fila 9, columna 9, / }).click();
    await pressed(page, /^1$/);
    await click(page, 'Esborra la casella');
    await click(page, 'Reinicia');
    // The keys go to the board only while nothing else was pressed.
    await comeBack(page, `/#${address}`);
    await playSudoku(page, solution);
    await state(page, null, 'Has completat el Sudoku!', { demo: false });
    await sendResult(page, 'Accepta');
    await open(page, `/#${address}`);
    await click(page, 'Surt de l’activitat');
    await hash(page).toBe('#/activities');
  });

  test(`wordle ${level} is played to its end`, async ({ page }) => {
    const address = `/activities/wordle?level=${level}`;
    await fromCatalogue(page, address);
    await click(page, 'Comença');
    // The keys on the screen: a word that is too short and one that is none.
    await pressed(page, /^Q/);
    await click(page, 'Envia');
    await expect(says(page, 'Escriu una paraula de 5 lletres.')).toBeVisible();
    for (let i = 0; i < 4; i++) await pressed(page, /^Q/);
    await click(page, 'Envia');
    await expect(says(page, 'Aquesta paraula no és al diccionari.')).toBeVisible();
    for (let i = 0; i < 5; i++) await click(page, 'Esborra');
    await click(page, 'Reinicia la partida');
    await comeBack(page, `/#${address}`);
    await playWordle(page);
    await state(page, null, /Has guanyat!|No has encertat/, { demo: false });
    await sendResult(page, 'Accepta');
    await restartAndLeave(page, address);
  });
}

for (const [level, cards] of [['guided', 18], ['std', 24], ['flex', 28]]) {
  test(`sorting ${level} is played to its end`, async ({ page }) => {
    const address = `/activities/sorting?level=${level}`;
    await fromCatalogue(page, address);
    await playSorting(page, cards);
    await state(page, null, ['Activitat completada!', STORED], { demo: false });
    await click(page, 'Reinicia');
    await state(page, null, /^Triangle, vermell/);
    await comeBack(page, `/#${address}`);
    await playSorting(page, cards);
    await expect(says(page, STORED)).toBeVisible();
    await click(page, 'Tanca');
    await hash(page).toBe('#/activities');
    await restartAndLeave(page, address, { restart: false });
  });
}

test('the Stroop test is taken to its end', async ({ page }) => {
  await fromCatalogue(page, '/tests/stroop');
  await playStroop(page);
  await state(page, null, ['Test completat!', 'Has completat el Test de Stroop.'], { demo: false });
  await click(page, 'Torna als tests');
  await hash(page).toBe('#/tests');
  await state(page, /Tests/, /Stroop Test/);
  await restartAndLeave(page, '/tests/stroop', { restart: false });
});

// Running out of time ends a game by another way, and sends its result too.
for (const [what, address, seconds, ended] of [
  ['the Stroop test', '/tests/stroop', 45, ['Test completat!', 'Has completat el Test de Stroop.']],
  ['sorting flex', '/activities/sorting?level=flex', 120, ['Temps esgotat', STORED]],
]) {
  test(`${what} runs out of time`, async ({ page }) => {
    await fromCatalogue(page, address);
    await click(page, 'Comença');
    await page.waitForTimeout(seconds * 1000);
    await state(page, null, ended, { demo: false });
  });
}

// A game's own strip leads out too.
test('the demo can be left from a running game', async ({ page }) => {
  await enterDemo(page, 'patient');
  await hash(page).toBe('#/patient');
  await comeBack(page, '/#/tests/stroop');
  await click(page, 'Comença');
  await click(page, 'Surt de la demo');
  await expectLeft(page);
});

// ----------------------------------------------------------- the doctor's actions

test.describe('the doctor', () => {
  test.use(DESKTOP);

  const tick = (page, name) => app(page).getByRole('checkbox', { name: `Selecciona ${name} per comparar` });
  const heading = /Els meus pacients/;

  test('searches, adds, filters, compares and unlinks down to nobody', async ({ page }) => {
    await enterDemo(page, 'doctor');
    await state(page, heading, Object.values(patientKeys));
    for (const filter of [/^Per revisar/, /^Tots/]) await toggle(page, filter);

    await search(page, ODD, says(page, 'Cap pacient coincideix amb la cerca'));
    await state(page, heading, 'Cap pacient coincideix amb la cerca');
    await search(page, 'anna', button(page, 'Afegeix Anna Prova'));
    await click(page, 'Afegeix Anna Prova');
    await expect(says(page, 'Pacient afegit a la teva llista.')).toBeVisible();
    await expect(link(page, 'Anna Prova')).toBeVisible();

    for (const name of Object.values(patientKeys).slice(0, 3)) await tick(page, name).click();
    await click(page, 'Compara');
    await state(page, null, ['Comparativa de pacients', 'Puntuació global'], { demo: false });
    await click(page, 'Tanca');

    for (const name of [...Object.values(patientKeys), 'Anna Prova']) {
      await click(page, `Desvincula ${name}`);
      await expect(link(page, name)).toHaveCount(0);
    }
    await state(page, heading, 'Encara no tens pacients assignats');
    await click(page, 'Cerca pacients');
    for (let i = 0; i < 2; i++) await click(page, 'Canvia entre tema clar i fosc');
    await click(page, 'NeuroSight, inici');
    await state(page, heading, 'Encara no tens pacients assignats');
  });

  for (const [key, name] of Object.entries(patientKeys)) {
    test(`opens ${name}: every tab, table, report and QR code`, async ({ page }) => {
      await enterDemo(page, 'doctor');
      await link(page, name).click();
      await hash(page).toBe(`#/doctor/patient?p=${key}`);
      await state(page, null, [name, 'Puntuació global']);

      const tables = async (title) => {
        await click(page, 'Taula');
        await state(page, null, title);
        await click(page, 'Gràfic');
      };
      await tables('Puntuacions per setmana');
      for (const series of ['Memòria', 'Paraules', 'Concentració', 'Global']) await toggle(page, series);
      const chart = app(page).getByRole('img', { name: /^Progressió global/ }).first();
      const box = await chart.boundingBox();
      for (const at of [0.1, 0.6, 0.9]) await page.mouse.move(box.x + box.width * at, box.y + box.height / 2);
      await page.mouse.click(box.x + box.width * 0.5, box.y + box.height / 2);

      await click(page, 'Velocitat');
      await state(page, null, 'Evolució de velocitat');
      await tables('Segons per completar, per setmana');
      await click(page, 'Parla');
      await state(page, null, 'Evolució de les mètriques de la parla');
      await click(page, 'Respostes');
      await state(page, null, ['Respostes de preguntes', 'Respostes del diari']);
      await click(page, 'Resultats');
      await state(page, null, ['Puntuació mitjana per àmbit', 'Puntuacions recents']);
      await click(page, 'Puntuacions');
      await state(page, null, name);

      await click(page, 'Descarrega l’informe');
      await state(page, null, [`Informe de ${name}`, 'A la demo, l’informe es mostra aquí i no es descarrega cap PDF.'], { demo: false });
      await click(page, 'Tanca');
      await click(page, 'Codi QR');
      await state(page, null, ['Codi QR de l’informe', 'Codi de mostra. No conté dades reals.'], { demo: false });
      await click(page, 'Tanca');
      await state(page, null, name);
      await click(page, 'Torna a Els meus pacients');
      await hash(page).toBe('#/doctor');
      await state(page, heading, name);
    });
  }

  test('leaves from the list and from a patient', async ({ page }) => {
    await enterDemo(page, 'doctor');
    await state(page, heading, 'Maria Exemple');
    await click(page, 'Tanca la sessió');
    await click(page, 'Cancel·la');
    await state(page, heading, 'Maria Exemple');
    await click(page, 'Tanca la sessió');
    await button(page, 'Tanca la sessió').last().click();
    await expectLeft(page);

    await enterDemo(page, 'doctor');
    await link(page, 'Maria Exemple').click();
    await state(page, null, 'Maria Exemple');
    await click(page, 'Surt de la demo');
    await expectLeft(page);
  });
});

// ------------------------------------------------------------- without a session

/** The landing, nothing of the demo in the browser, and its screens closed. */
async function expectLeft(page) {
  await expect(button(page, 'EN, switch to English')).toBeVisible();
  await expect(button(page, 'Surt de la demo')).toHaveCount(0);
  await expect.poll(() => page.evaluate(() => Object.keys(sessionStorage))).toEqual([]);
  await page.reload();
  await open(page, page.url());
  await expect(button(page, 'EN, switch to English')).toBeVisible();
  await page.goBack();
  await page.waitForTimeout(500);
  await expect(button(page, 'Surt de la demo')).toHaveCount(0);
  // Back may leave the site: the checks after the test read the app's storage.
  await comeBack(page);
}

test('after the demo every one of its addresses leads to sign-in', async ({ page }) => {
  await enterDemo(page, 'patient');
  await hash(page).toBe('#/patient');
  await click(page, 'Surt de la demo');
  await expectLeft(page);
  for (const [role, address] of ROUTES.filter(([who]) => who)) {
    await test.step(`${role} ${address}`, async () => {
      await comeBack(page, `/#${address}`);
      await hash(page).toBe('#/auth');
      await state(page, /Benvingut de nou/, 'Demo pacient', { demo: false });
    });
  }
  for (const [old, now] of [['/landing', '#/'], ['/initial', '#/'], ['/login', '#/auth'], ['/register', '#/auth/register'], ['/nowhere', '#/']]) {
    await comeBack(page, `/#${old}`);
    await at(page, now.slice(1));
  }
});

// ------------------------------------------------------------------- the landing

const MEMBERS = [
  ['Erik Batiste', 'erikbatisteviader', 'Ki-re'],
  ['Oriol Orbea', null, null],
  ['Ernest Rull', 'ernest-rull-turigas', 'Yearsuck'],
  ['Kaleb Grove', null, null],
];

for (const [device, use] of [['phone', {}], ['desktop', DESKTOP]]) {
  test.describe(`the landing on a ${device}`, () => {
    test.use(use);

    test(`${device}: every section, dialog, language and theme of the landing`, async ({ page, seen }) => {
      // Who is where is read from the app, not written twice.
      const team = fs.readFileSync(path.join(__dirname, '../../lib/features/screens/landing/places/team_place.dart'), 'utf8');
      const where = Object.fromEntries([...team.matchAll(/key: '(\w+)', linkedin: '([^']+)', github: '([^']+)'/g)]
        .map((m) => [m[1], [`https://www.linkedin.com/in/${m[2]}/`, `https://github.com/${m[3]}`]]));
      expect(Object.keys(where)).toHaveLength(MEMBERS.length);
      seen.expected = [];

      await comeBack(page, '/');
      const sections = ['La boira', 'La parla', 'Com funciona', 'L’equip', 'Inici'];
      // The dock, then the button that leads on, round to the start.
      const dock = (name) => app(page).getByRole('group', { name: /^(Seccions|Sections)$/ })
        .getByRole('button', { name, exact: true }).click();
      for (const [i, name] of sections.entries()) {
        await dock(name);
        await at(page, ['/boira', '/parla', '/com', '/equip', '/'][i]);
      }
      if (page.viewportSize().width >= 390) {
        for (const address of ['/boira', '/parla', '/com', '/equip', '/']) {
          await app(page).getByRole('button', { name: /^(La boira|La parla|Com funciona|L’equip|Torna a l’inici)$/ }).last().click();
          await at(page, address);
        }
      }

      await dock('La parla');
      const chips = app(page).getByRole('group', { name: 'Mètriques d’aquesta frase' }).getByRole('switch');
      await expect(chips.first()).toBeVisible();
      const count = await chips.count();
      expect(count).toBeGreaterThan(2);
      for (let i = 0; i < count; i++) await chips.nth(i).click();
      await click(page, 'Veure les nou mètriques');
      await state(page, null, ['Les nou mètriques', 'Velocitat (WPM)'], { demo: false });
      await click(page, 'Tanca');

      await dock('Com funciona');
      for (const step of ['Juga', 'Ho explica al diari', 'El metge veu el canvi', 'El pacient parla']) {
        await pressed(page, new RegExp(step));
        await state(page, /Com funciona/, step, { demo: false });
      }

      await dock('L’equip');
      await click(page, 'Tecnologies utilitzades');
      await state(page, null, ['Flutter', 'Azure OpenAI'], { demo: false });
      await click(page, 'Tanca');
      for (const [name] of MEMBERS) {
        await pressed(page, new RegExp(name));
        await expect(button(page, 'LinkedIn')).toBeVisible();
        await click(page, 'LinkedIn');
        await click(page, 'GitHub');
        seen.expected.push(...where[name.split(' ')[0].toLowerCase()]);
        await click(page, 'Tanca');
      }

      await click(page, 'EN, switch to English');
      await state(page, /The team/, 'Erik Batiste', { demo: false });
      await click(page, 'Technologies used');
      await click(page, 'Close');
      for (let i = 0; i < 2; i++) await click(page, 'Switch between light and dark theme');
      await dock('Start');
      // Kept over a reload.
      await page.reload();
      await open(page, page.url());
      await expect(button(page, 'Patient demo').first()).toBeVisible();
      await click(page, 'CA, canvia al català');
      await click(page, 'Canvia entre tema clar i fosc');
      await click(page, 'NeuroSight');
      await dock('L’equip');
      await click(page, 'Entra amb un compte');
      await hash(page).toBe('#/auth');
      await state(page, /Benvingut de nou/, 'Demo doctor', { demo: false });
    });
  });
}

// Nothing is submitted: signing in or registering is not the demo.
test('every field of sign-in and registration takes any character', async ({ page }) => {
  const box = (name) => app(page).getByRole('textbox', { name, exact: name === 'Nom' });
  await comeBack(page, '/#/auth');
  await type(page, box('Email'), ODD);
  await type(page, box('Contrasenya'), ODD);
  await click(page, 'Mostra la contrasenya');
  await toggle(page, 'Crea un compte');
  await state(page, /Crea un compte/, 'Soc metge', { demo: false });
  await says(page, 'Soc metge').click();
  await click(page, 'Continua');
  await state(page, /Registre de metge/, 'Crea el compte', { demo: false });
  for (const name of ['Nom', 'Cognoms', 'Email', 'Contrasenya']) await type(page, box(name), ODD);
  await click(page, 'Enrere');
  await says(page, 'Soc pacient').click();
  await click(page, 'Continua');
  for (const name of ['Nom', 'Cognoms', 'Email', 'Contrasenya']) await type(page, box(name), ODD);
  await fill(page, 'Email', 'anna@exemple.cat');
  await fill(page, 'Contrasenya', 'Strong12');
  await click(page, 'Continua');
  await app(page).getByRole('button', { name: /Sexe/ }).click();
  await click(page, 'Dona');
  // The numbers' fields may refuse letters; they still have to be typed into.
  for (const name of ['Edat', 'Alçada (cm)', 'Pes (kg)']) {
    await box(name).click();
    await page.keyboard.type(ODD);
    await page.waitForTimeout(300);
  }
  for (const name of ['Diagnòstic', 'Tractament']) await type(page, box(name), ODD);
  await state(page, /Registre de pacient/, 'Crea el compte', { demo: false });
  await click(page, 'Enrere');
  await toggle(page, 'Inicia sessió');
  await state(page, /Benvingut de nou/, 'Demo pacient', { demo: false });
});
