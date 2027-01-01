// The walks of plan 5.5 with the keyboard only, on the production build: focus is
// never lost or off the screen, Escape closes the top layer and focus goes back
// to what opened it.
const { test, expect } = require('@playwright/test');
const { ready, semantics, watch, app, button, open } = require('../helpers.cjs');

/** What has the focus: its name, and where it is. */
const focused = (page) => page.evaluate(() => {
  const e = document.activeElement;
  if (!e || !e.closest('flt-semantics-host')) return null;
  const r = e.getBoundingClientRect();
  return {
    name: (e.getAttribute('aria-label') || e.textContent || e.value || '').replace(/\s+/g, ' ').trim(),
    left: r.left, top: r.top, right: r.right, bottom: r.bottom,
  };
});

/** Fails when the focus is gone, or no part of it is on the screen. */
async function expectSeen(page, what) {
  await expect.poll(async () => {
    const f = await focused(page);
    if (!f) return `${what}: focus lost`;
    const { width, height } = page.viewportSize();
    return f.bottom > 0 && f.top < height && f.right > 0 && f.left < width
      ? 'seen' : `${what}: off screen ${JSON.stringify(f)}`;
  }).toBe('seen');
}

/**
 * Presses [key] and waits for the focus to move. It may stay where it is, as a
 * press that reaches nothing new does, so the wait gives up after a while.
 */
async function move(page, key) {
  const from = await page.evaluateHandle(() => document.activeElement);
  await page.keyboard.press(key);
  await page.waitForFunction((e) => document.activeElement !== e, from, { timeout: 2000 }).catch(() => {});
  await from.dispose();
}

/** Whether the focus went out of the page, to where the browser's own controls are. */
const outside = (page) => page.evaluate(
  () => ['BODY', 'FLUTTER-VIEW'].includes(document.activeElement?.tagName));

/**
 * Presses Tab until [name] has the focus; every stop on the way is seen.
 * One exception: past its last control the page may be left, for two stops and
 * once only, as on any web page.
 */
async function tabTo(page, name, key = 'Tab') {
  const matches = (f) => f && (name instanceof RegExp ? name.test(f.name) : f.name === name);
  if (matches(await focused(page))) return;
  // The walk is quick: a page that is still loading would be left twice before
  // the control is there to find.
  await expect.poll(async () => (await page.evaluate(() =>
    [...document.querySelectorAll('flt-semantics-host [tabindex], flt-semantics-host input')].map(
      (e) => (e.getAttribute('aria-label') || e.textContent || e.value || '').replace(/\s+/g, ' ').trim())))
    .some((found) => matches({ name: found })), `${name} is not on the page`).toBe(true);
  const passed = [];
  let out = 0;
  let wraps = 0;
  for (let i = 0; i < 90; i++) {
    await move(page, key);
    if (await outside(page)) {
      if (out === 0) wraps++;
      expect(++out, `focus outside the page after "${passed.at(-1)}"`).toBeLessThanOrEqual(2);
      expect(wraps, `the page left twice, looking for ${name}`).toBeLessThanOrEqual(1);
      continue;
    }
    out = 0;
    await expectSeen(page, `after "${passed.at(-1)}"`);
    const f = await focused(page);
    if (matches(f)) return;
    passed.push(f.name.slice(0, 40));
  }
  throw new Error(`${name} never focused: ${[...new Set(passed)].join(' | ')}`);
}

/**
 * After a page has changed in place, the focus is still on the screen: a node
 * the engine builds anew takes the focus of what is inside with it.
 */
async function stays(page, what) {
  await page.waitForTimeout(1000);
  await expectSeen(page, what);
}

async function enter(page, name, key = 'Enter') {
  await tabTo(page, name);
  await page.keyboard.press(key);
}

/**
 * Opens the dialog of [opener] with the keyboard, closes it with Escape and
 * finds the focus back.
 */
async function dialog(page, opener, inside) {
  await enter(page, opener);
  await expect(button(page, inside).first()).toBeVisible();
  await page.waitForTimeout(500);
  await expectSeen(page, 'in the dialog');
  await page.keyboard.press('Escape');
  await expect(button(page, inside)).toHaveCount(0);
  await expect.poll(async () => (await focused(page))?.name).toMatch(opener);
}

for (const [size, use] of Object.entries({
  '1440x900': { viewport: { width: 1440, height: 900 }, isMobile: false, hasTouch: false },
  '390x844': { viewport: { width: 390, height: 844 } },
})) {
  test.describe(size, () => {
    test.use(use);
    test.beforeEach(async ({ context }) => { await watch(context); });

    test('landing to the end and back', async ({ page }) => {
      await open(page, '/');
      await dialog(page, /^Veure les nou mètriques$/, 'Tanca');
      await dialog(page, /Oriol Orbea/, 'Tanca');
      await dialog(page, /^Tecnologies utilitzades$/, 'Tanca');
      await tabTo(page, 'Entra amb un compte');
      // And back, to the first button of the start.
      await tabTo(page, 'Demo pacient', 'Shift+Tab');
    });

    test('Tab alone reaches the way out of the demo', async ({ page }) => {
      await open(page, '/');
      await enter(page, 'Demo pacient');
      await expect(page).toHaveURL(/#\/patient$/);
      await tabTo(page, 'Surt de la demo');
    });

    test('a whole name can be typed into the doctor search', async ({ page }) => {
      // The list stops and starts being scrollable as it is filtered.
      await open(page, '/');
      await enter(page, 'Demo doctor');
      await expect(page).toHaveURL(/#\/doctor$/);
      await tabTo(page, /nom o cognom/i);
      await page.waitForTimeout(300);
      for (const key of [...'anna', 'Backspace', 'Backspace', 'Backspace', ...'nna']) {
        await page.keyboard.press(key);
        await page.waitForTimeout(500);
      }
      await expect(app(page).locator('input')).toHaveValue('anna');
      await expect.poll(async () => (await focused(page))?.name).toMatch(/nom o cognom/i);
    });

    test('the focus stays when the code page changes in place', async ({ page }) => {
      await open(page, '/');
      await enter(page, 'Demo pacient');
      await expect(page).toHaveURL(/#\/patient$/);
      await enter(page, 'Informe');
      await expect(page).toHaveURL(/#\/qr$/);
      await enter(page, 'Genera el QR');
      await expect(button(page, 'Colors')).toBeVisible();
      await stays(page, 'code made');
      await tabTo(page, 'Com fer-ho, pestanya seleccionada');
      await page.keyboard.press('ArrowRight');
      await expect.poll(async () => (await focused(page))?.name).toBe('Colors, pestanya seleccionada');
      await stays(page, 'other tab');
      // The card of "Supera’t" turns in place.
      if (size === '390x844') await enter(page, 'Més');
      await enter(page, 'Supera’t');
      await expect(page).toHaveURL(/#\/superat$/);
      await enter(page, 'Gira la targeta');
      await stays(page, 'card turned');
    });

    test('demo patient records, plays a game and leaves', async ({ page }) => {
      await open(page, '/');
      await enter(page, 'Demo pacient');
      await expect(page).toHaveURL(/#\/patient$/);
      await enter(page, 'Prem per començar');
      await expect(app(page).getByRole('button', { name: 'Atura i envia' })).toBeVisible();
      await stays(page, 'recording');
      // The button refuses until the shortest recording is over.
      await expect(app(page).getByText(/Quan acabis/)).toBeVisible({ timeout: 20000 });
      await enter(page, 'Atura i envia');
      await expect(app(page).getByRole('heading', { name: 'Resposta enregistrada!' })).toBeVisible();
      await stays(page, 'answer recorded');
      await enter(page, 'Activitats');
      await expect(page).toHaveURL(/#\/activities$/);
      await enter(page, 'Tests');
      await expect(page).toHaveURL(/#\/tests$/);
      await enter(page, /^Stroop Test/);
      await expect(page).toHaveURL(/#\/tests\/stroop$/);
      await enter(page, 'Comença');
      await stays(page, 'game started');
      await tabTo(page, 'Vermell');
      for (let item = 0; item < 20; item++) {
        await page.keyboard.press('Enter');
        await page.waitForTimeout(150);
        await expectSeen(page, `item ${item}`);
      }
      await stays(page, 'game over');
      await expect(button(page, 'Torna als tests')).toBeVisible();
      await enter(page, 'Torna als tests');
      await expect(page).toHaveURL(/#\/tests$/);
      await expectSeen(page, 'back from the game');
      // The sidebar signs out on the wide page, "Més" holds it on the phone.
      if (size === '390x844') {
        await dialog(page, /^Més$/, 'Tanca');
        await enter(page, 'Més');
        await enter(page, 'Tanca la sessió');
      } else {
        await dialog(page, /^Tanca la sessió$/, 'Cancel·la');
        await enter(page, 'Tanca la sessió');
      }
      await expect(button(page, 'Cancel·la')).toBeVisible();
      await enter(page, 'Tanca la sessió');
      await expect(page).toHaveURL(/:\d+\/(#\/)?$/);
    });

    test('demo doctor searches, adds, unlinks, compares and reads a patient', async ({ page }) => {
      await open(page, '/');
      await enter(page, 'Demo doctor');
      await expect(page).toHaveURL(/#\/doctor$/);
      // Search and add.
      await tabTo(page, /nom o cognom/i);
      await page.waitForTimeout(300);
      await page.keyboard.type('anna', { delay: 60 });
      await expect(button(page, 'Afegeix Anna Prova')).toBeVisible();
      await enter(page, 'Afegeix Anna Prova');
      await expect(button(page, 'Desvincula Anna Prova')).toBeVisible();
      await stays(page, 'added');
      await enter(page, 'Desvincula Anna Prova');
      await expect(button(page, 'Desvincula Anna Prova')).toHaveCount(0);
      await stays(page, 'unlinked');
      // Compare.
      await enter(page, 'Selecciona Demo Pacient per comparar', 'Space');
      await enter(page, 'Selecciona Maria Exemple per comparar', 'Space');
      await stays(page, 'two selected');
      await dialog(page, /^Compara/, 'Tanca');
      // The patient, every tab, the table, the report and the code.
      await enter(page, 'Demo Pacient');
      await expect(page).toHaveURL(/#\/doctor\/patient\?p=08a865c2$/);
      await enter(page, 'Taula');
      await expect(button(page, 'Gràfic')).toBeVisible();
      await stays(page, 'table');
      // One Tab stop for the rail; the arrows select the others (NsTabs).
      // Backwards: after the table view the phone's forward order skips the
      // selected tab (same open fault as the demo strip).
      await tabTo(page, 'Puntuacions, pestanya seleccionada', 'Shift+Tab');
      for (const tab of ['Velocitat', 'Parla', 'Respostes', 'Resultats']) {
        await page.keyboard.press('ArrowRight');
        await expect.poll(async () => (await focused(page))?.name, tab).toBe(`${tab}, pestanya seleccionada`);
        await expectSeen(page, `tab ${tab}`);
      }
      await dialog(page, /^Descarrega l’informe$/, 'Tanca');
      await dialog(page, /^Codi QR$/, 'Tanca');
    });
  });
}
