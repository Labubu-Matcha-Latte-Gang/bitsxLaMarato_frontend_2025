const { test, expect } = require('@playwright/test');
const { ready, watch, enterDemo } = require('../helpers.cjs');

// Plan 3.4: bypass CSP here so Playwright's request listener sees any outside request.
test.use({ bypassCSP: true });

// The pictures of the old landing's team section; the list empties when the new landing replaces it.
const ALLOWED_GITHUB = [96847443, 145404641, 118774478, 72881364]
  .map((id) => `https://avatars.githubusercontent.com/u/${id}?s=200`);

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

  const logoutButton = page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' });
  await expect(logoutButton).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'doctor']]);

  await page.reload();
  await ready(page);
  await expect(logoutButton).toBeVisible();
  // Wait for the doctor bootstrap/patient-list loop to finish before signing out,
  // because the old DoctorHomePage loops getPatientData without checking mounted.
  await expect(
    page.locator('flt-semantics-host').getByRole('button', { name: 'Desvincular' }).first()
  ).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'doctor']]);

  await logoutButton.click();
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' }).click();
  await expect(
    page.locator('flt-semantics-host').getByRole('button', { name: "ENTRA A L'APP" })
  ).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside.filter((url) => !ALLOWED_GITHUB.includes(url))).toEqual([]);
  expect(api).toEqual([]);
});

test('patient demo stays in memory, calls no API and clears on sign out', async ({ page, context }) => {
  const { outside, api } = await watch(context);

  await enterDemo(page, 'patient');

  const logoutButton = page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' });
  await expect(logoutButton).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  await logoutButton.click();
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' }).click();
  await expect(
    page.locator('flt-semantics-host').getByRole('button', { name: "ENTRA A L'APP" })
  ).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside.filter((url) => !ALLOWED_GITHUB.includes(url))).toEqual([]);
  expect(api).toEqual([]);
});

test('patient demo survives reload onto patient home without API or outside requests', async ({ page, context }) => {
  const { outside, api } = await watch(context);

  await enterDemo(page, 'patient');

  const logoutButton = page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' });
  await expect(logoutButton).toBeVisible();
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  await page.reload();
  await ready(page);
  await expect(
    page.locator('flt-semantics-host').getByRole('button', { name: 'Permetre micròfon' })
  ).toBeVisible();
  expect(page.url()).toContain('#/patient');
  expectCleanStorage(await readStorage(page), [['ns.demo', 'patient']]);

  // Sign out after reload through PatientShell ("Més" on phone viewport -> "Tanca la sessió").
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Més' }).click();
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Tanca la sessió' }).click();
  await page.locator('flt-semantics-host').getByRole('button', { name: 'Tanca la sessió' }).click();
  await expect(
    page.locator('flt-semantics-host').getByRole('button', { name: "ENTRA A L'APP" })
  ).toBeVisible();

  expectCleanStorage(await readStorage(page), []);
  expect(outside.filter((url) => !ALLOWED_GITHUB.includes(url))).toEqual([]);
  expect(api).toEqual([]);
});
