// The doctor's list in the browser's semantics tree. The demo: no request leaves the app.
const { test, expect } = require('@playwright/test');
const { enterDemo, watch } = require('../helpers.cjs');

test.use({ viewport: { width: 1440, height: 900 }, isMobile: false, hasTouch: false });

test('every patient is one named link, apart from the checkbox and Desvincula', async ({ context, page }) => {
  const seen = await watch(context);
  await enterDemo(page, 'doctor');
  const app = page.locator('flt-semantics-host');
  const names = ['Demo Pacient', 'Pere Fictici', 'Maria Exemple', 'Joan Mostra'];
  for (const name of names) {
    await expect(app.getByRole('link', { name, exact: true })).toHaveCount(1);
    await expect(app.getByRole('button', { name, exact: true })).toHaveCount(0);
    await expect(app.getByRole('checkbox', { name: `Selecciona ${name} per comparar` })).toHaveCount(1);
    await expect(app.getByRole('button', { name: `Desvincula ${name}` })).toHaveCount(1);
  }

  // Enter and a click each open the patient once: one step back is the list again.
  const link = app.getByRole('link', { name: 'Maria Exemple' });
  for (const activate of [async () => { await link.focus(); await page.keyboard.press('Enter'); }, () => link.click()]) {
    await activate();
    await expect(app.getByRole('button', { name: 'Codi QR' })).toBeVisible();
    await expect(page).toHaveURL(/#\/doctor\/patient\?p=6c160bdb$/);
    await page.goBack();
    await expect(page).toHaveURL(/#\/doctor$/);
    await expect(app.getByRole('link', { name: 'Maria Exemple' })).toBeVisible();
  }
  expect(seen.outside).toEqual([]);
  expect(seen.api).toEqual([]);
});
