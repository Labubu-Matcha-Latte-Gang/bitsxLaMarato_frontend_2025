// What only the browser's tree and pixels can show: what is announced, the name
// of the current page and tab, a visible focus ring and the reflow at 320 px.
const { test, expect } = require('@playwright/test');
const { fakeApi, PASSWORD } = require('../fake-api.cjs');
const { app, button, link, hash, open, fill, watch } = require('../helpers.cjs');

const DESKTOP = { viewport: { width: 1440, height: 900 }, isMobile: false, hasTouch: false };
const PHONE = { viewport: { width: 390, height: 844 } };

test.use({ launchOptions: { args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'] } });

/** Records what the polite announcer is given from now on. */
async function listen(page) {
  await page.locator('flt-announcement-polite').evaluate((region) => {
    window.__said = [];
    window.__listener?.disconnect();
    window.__listener = new MutationObserver((changes) => {
      for (const change of changes) {
        for (const node of change.addedNodes) window.__said.push(node.textContent.replace(/\u00a0/g, '').trim());
      }
    });
    window.__listener.observe(region, { childList: true });
  });
}
const said = (page) => page.evaluate(() => window.__said);
const times = async (page, text) => (await said(page)).filter((message) => message.includes(text)).length;

async function signInPatient(page) {
  await open(page, '/#/auth');
  await fill(page, 'Email', 'pau.prova@example.test');
  await fill(page, 'Contrasenya', PASSWORD);
  await button(page, 'Inicia sessió').last().click();
  await hash(page).toBe('#/patient');
}

async function demo(page, role) {
  await open(page, '/');
  await button(page, role === 'doctor' ? 'Demo doctor' : 'Demo pacient').first().click();
  await hash(page).toBe(role === 'doctor' ? '#/doctor' : '#/patient');
}

test.describe('the recorder is announced', () => {
  test.use({ ...DESKTOP, permissions: ['microphone'] });

  test('started, sending and saved, each once, never the clock', async ({ context, page }) => {
    await fakeApi(context);
    await signInPatient(page);
    await listen(page);
    await button(page, 'Prem per començar').click();
    await expect.poll(() => times(page, 'Gravant…')).toBe(1);
    await expect.poll(() => times(page, 'Quan acabis'), { timeout: 20000 }).toBe(1);
    await button(page, 'Atura i envia').click();
    await expect.poll(() => times(page, 'Resposta enregistrada!')).toBe(1);
    expect(await times(page, 'S’està processant la resposta')).toBe(1);
    expect(await times(page, 'Gravant…')).toBe(1);
    expect((await said(page)).filter((message) => /\d\d:\d\d/.test(message))).toEqual([]);
  });

  test('a refused microphone, with the remedy', async ({ context, page }) => {
    await context.addInitScript(() => {
      navigator.mediaDevices.getUserMedia = () =>
        Promise.reject(new DOMException('Permission denied', 'NotAllowedError'));
    });
    await fakeApi(context);
    await signInPatient(page);
    await listen(page);
    await button(page, 'Prem per començar').click();
    await expect.poll(() => times(page, 'No podem sentir-te')).toBe(1);
    expect(await times(page, 'El navegador ha bloquejat el micròfon.')).toBe(1);
    await button(page, 'Torna a demanar el micròfon').click();
    await expect.poll(() => times(page, 'No podem sentir-te')).toBe(2);
  });
});

test.describe('short messages are announced', () => {
  test.beforeEach(async ({ context }) => { await watch(context); });

  test('the report code and the number of results', async ({ page }) => {
    await page.setViewportSize(DESKTOP.viewport);
    await demo(page, 'patient');
    await open(page, '/#/qr');
    await listen(page);
    await button(page, 'Genera el QR').click();
    await expect.poll(() => times(page, 'El codi QR està a punt.')).toBe(1);
    expect(await times(page, 'S’està generant…')).toBe(1);
    await open(page, '/#/activities');
    await listen(page);
    await fill(page, /Cerca/, 'memory');
    await expect.poll(async () => (await said(page)).filter((m) => /^\d+ resultats?$/.test(m))).toHaveLength(1);
  });
});

test('the number keys answer in the browser', async ({ context, page }) => {
  await watch(context);
  await page.setViewportSize(DESKTOP.viewport);
  await demo(page, 'patient');
  await open(page, '/#/tests/stroop');
  await button(page, 'Comença').click();
  await expect(app(page).getByText(/1 de 20/).or(app(page).getByLabel(/1 de 20/)).first()).toBeVisible();
  await page.keyboard.press('1');
  await expect(app(page).getByText(/2 de 20/).or(app(page).getByLabel(/2 de 20/)).first()).toBeVisible();
});

test.describe('the current page and tab are in the name', () => {
  test.beforeEach(async ({ context }) => { await watch(context); });

  test('sidebar and doctor tabs', async ({ browser, page }) => {
    await page.setViewportSize(DESKTOP.viewport);
    await demo(page, 'patient');
    await expect(button(page, 'Avui, pàgina actual')).toBeVisible();
    await expect(button(page, 'Diari')).toBeVisible();
    await button(page, 'Surt de la demo').click();
    await button(page, 'Demo doctor').first().click();
    await link(page, 'Demo Pacient').click();
    await expect(button(page, 'Puntuacions, pestanya seleccionada')).toBeVisible();
    await button(page, 'Velocitat').click();
    await expect(button(page, 'Velocitat, pestanya seleccionada')).toBeVisible();
    await expect(button(page, 'Puntuacions')).toBeVisible();
  });

  test('bottom bar and Més', async ({ page }) => {
    await demo(page, 'patient');
    await expect(button(page, 'Avui, pàgina actual')).toBeVisible();
    await button(page, 'Més').click();
    await button(page, 'Supera’t').click();
    await hash(page).toBe('#/superat');
    await button(page, 'Més, pàgina actual').click();
    await expect(button(page, 'Supera’t, pàgina actual')).toBeVisible();
    await expect(button(page, 'Tests')).toBeVisible();
  });

  test('the landing bar', async ({ page }) => {
    await page.setViewportSize(DESKTOP.viewport);
    await open(page, '/');
    await expect(app(page).getByRole('button', { name: /, pàgina actual$/ })).toHaveCount(1);
  });
});

/** How the control looks with and without the keyboard's focus. */
async function ringShows(page, control, { across = 8, down = 8 } = {}) {
  await expect(control).toBeVisible();
  const name = await control.evaluate((e) => e.getAttribute('aria-label') || e.textContent);
  const focused = () => page.evaluate(() => {
    const e = document.activeElement;
    return e.getAttribute('aria-label') || e.textContent;
  });
  await page.waitForTimeout(800);
  const box = await control.boundingBox();
  const clip = {
    x: Math.max(0, box.x - across), y: Math.max(0, box.y - down),
    width: box.width + 2 * across, height: box.height + 2 * down,
  };
  const before = await page.screenshot({ clip });
  for (let i = 0; i < 60 && (await focused()) !== name; i++) {
    await page.keyboard.press('Tab');
    await page.waitForTimeout(150);
  }
  expect(await focused()).toBe(name);
  await page.waitForTimeout(800);
  expect((await page.screenshot({ clip })).equals(before), `${name}: no ring`).toBe(false);
}

test.describe('a focus ring is drawn', () => {
  test.use(DESKTOP);
  test.beforeEach(async ({ context }) => { await watch(context); });

  for (const [kind, role, address, control, room] of [
    ['filled button', 'patient', '/#/qr', (page) => button(page, 'Genera el QR')],
    ['sidebar entry', 'patient', null, (page) => button(page, 'Diari')],
    ['icon button', 'patient', null, (page) => button(page, /^Canvia/).first()],
    ['recorder button', 'patient', null, (page) => button(page, 'Prem per començar')],
    ['text link of the strip', 'patient', null, (page) => button(page, 'Surt de la demo')],
    ['chip', 'doctor', null, (page) => app(page).getByRole('switch', { name: /^Per revisar/ })],
    ['unlink button', 'doctor', null, (page) => app(page).getByRole('button', { name: /^Desvincula/ }).first()],
    // The ring of a patient's name goes round the whole row.
    ['patient link of a row', 'doctor', null, (page) => link(page, 'Maria Exemple'), { across: 600, down: 40 }],
    ['line button', 'doctor', '/#/doctor/patient?p=08a865c2', (page) => button(page, 'Torna a Els meus pacients')],
    ['text button', 'doctor', '/#/doctor/patient?p=08a865c2', (page) => button(page, 'Taula')],
    ['tab', 'doctor', '/#/doctor/patient?p=08a865c2', (page) => button(page, 'Puntuacions, pestanya seleccionada')],
    ['tonal button', null, '/#/auth', (page) => button(page, 'Demo pacient')],
  ]) {
    test(kind, async ({ page }) => {
      if (role) await demo(page, role);
      if (address) await open(page, address);
      await ringShows(page, control(page), room);
    });
  }
});

test.describe('no horizontal overflow at 320 px', () => {
  test.use({ viewport: { width: 320, height: 640 } });
  test.beforeEach(async ({ context }) => { await watch(context); });

  /**
   * The controls and texts that reach past the window's sides. What is in a row
   * that scrolls sideways by design (tabs, chips, a table) is reached by it.
   */
  const outside = (page) => app(page).evaluate((host) => [...host.querySelectorAll('flt-semantics')]
    .filter((e) => !e.querySelector('flt-semantics') && (e.getAttribute('aria-label') || e.textContent).trim())
    .filter((e) => {
      for (let up = e.parentElement; up !== host; up = up.parentElement) {
        if (up.style.overflowX === 'scroll') return false;
      }
      return true;
    })
    .map((e) => ({ name: (e.getAttribute('aria-label') || e.textContent).trim().slice(0, 40), ...e.getBoundingClientRect().toJSON() }))
    .filter((r) => r.width > 0 && (r.left < -1 || r.right > 321))
    .map((r) => `${r.name}: ${Math.round(r.left)} to ${Math.round(r.right)}`));

  for (const [role, paths] of [
    [null, ['/', '/auth', '/auth/register']],
    ['patient', ['/patient', '/diary', '/activities', '/tests', '/recommended', '/superat', '/qr']],
    ['doctor', ['/doctor', '/doctor/patient?p=08a865c2']],
  ]) {
    test(`${role ?? 'nobody'}: ${paths.join(' ')}`, async ({ page }) => {
      if (role) await demo(page, role);
      const found = {};
      for (const path of paths) {
        await open(page, `/#${path}`);
        await page.waitForTimeout(1500);
        const wide = await outside(page);
        if (wide.length) found[path] = wide;
      }
      expect(found).toEqual({});
    });
  }
});
