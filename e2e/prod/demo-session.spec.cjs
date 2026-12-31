const { test, expect } = require('@playwright/test');
const { ready, semantics, watch, enterDemo } = require('../helpers.cjs');

// Plan 3.4: bypass CSP here so Playwright's request listener sees any outside request.
test.use({ bypassCSP: true });

/** The landing's language button: only the landing has one. */
const landing = (page) =>
  page.locator('flt-semantics-host').getByRole('button', { name: 'EN, switch to English' });

async function readStorage(page) {
  return page.evaluate(() => ({
    session: Object.entries(sessionStorage),
    localKeys: Object.keys(localStorage),
  }));
}

function expectCleanStorage(storage, expectedSession) {
  expect(storage.session).toEqual(expectedSession);
  expect(storage.localKeys.filter((k) => k !== 'flutter.theme_mode')).toEqual([]);
}

test('doctor demo stays in memory, survives reload, calls no API and clears on sign out', async ({ page, context }) => {
  const { outside, api } = await watch(context);

  await enterDemo(page, 'doctor');

  const host = page.locator('flt-semantics-host');
  const logoutButton = host.getByRole('button', { name: 'Tanca la sessió' });
  await expect(logoutButton).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'doctor']]);

  await page.reload();
  await ready(page);
  await expect(logoutButton).toBeVisible();
  const unlink = host.getByRole('button', { name: 'Desvincula Maria Exemple' });
  await expect(unlink).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'doctor']]);

  // An unlink lives in memory only: a reload brings the original list back.
  await unlink.click();
  await expect(unlink).toHaveCount(0);
  await page.reload();
  await ready(page);
  await expect(unlink).toBeVisible();

  await logoutButton.click();
  await host.getByRole('button', { name: 'Tanca la sessió' }).last().click();
  await expect(landing(page)).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside).toEqual([]);
  expect(api).toEqual([]);
});

test('patient demo stays in memory, calls no API and clears on sign out', async ({ page, context }) => {
  const { outside, api } = await watch(context);

  await enterDemo(page, 'patient');

  const host = page.locator('flt-semantics-host');
  await expect(host.getByRole('button', { name: 'Prem per començar' })).toBeVisible();
  expect(page.url()).toContain('#/patient');
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  await host.getByRole('button', { name: 'Més' }).click();
  await host.getByRole('button', { name: 'Tanca la sessió' }).click();
  await host.getByRole('button', { name: 'Tanca la sessió' }).click();
  await expect(landing(page)).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside).toEqual([]);
  expect(api).toEqual([]);
});

test('patient demo survives reload onto patient home without API or outside requests', async ({ page, context }) => {
  const { outside, api } = await watch(context);

  await enterDemo(page, 'patient');

  const host = page.locator('flt-semantics-host');
  await expect(host.getByRole('button', { name: 'Prem per començar' })).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  await page.reload();
  await ready(page);
  await expect(
    host.getByRole('button', { name: 'Prem per començar' })
  ).toBeVisible();
  expect(page.url()).toContain('#/patient');
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  // Sign out after reload through PatientShell ("Més" on phone viewport -> "Tanca la sessió").
  await host.getByRole('button', { name: 'Més' }).click();
  await host.getByRole('button', { name: 'Tanca la sessió' }).click();
  await host.getByRole('button', { name: 'Tanca la sessió' }).click();
  await expect(landing(page)).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside).toEqual([]);
  expect(api).toEqual([]);
});

for (const [role, button, home] of [
  ['patient', 'Demo pacient', '#/patient'],
  ['doctor', 'Demo doctor', '#/doctor'],
]) {
  // The landing offers each role twice: on its first place and under the team.
  for (const [place, path, nth] of [
    ['start', '/', 0],
    ['team', '/#/equip', 1],
  ]) {
    test(`the landing's ${role} button on the ${place} place starts the demo, calling no API`, async ({ page, context }) => {
      const { outside, api } = await watch(context);
      await page.goto(path);
      await ready(page);
      await semantics(page);
      const buttons = page.locator('flt-semantics-host').getByRole('button', { name: button });
      await expect(buttons).toHaveCount(2);
      // In page order, and the one of this place is the one in the window.
      await expect(buttons.nth(nth)).toBeInViewport();
      await expect(buttons.nth(1 - nth)).not.toBeInViewport();
      await buttons.nth(nth).click();
      await expect.poll(() => new URL(page.url()).hash).toBe(home);
      expectCleanStorage(await readStorage(page), [['ns.demo', role]]);
      expect(outside).toEqual([]);
      expect(api).toEqual([]);
    });
  }
}
