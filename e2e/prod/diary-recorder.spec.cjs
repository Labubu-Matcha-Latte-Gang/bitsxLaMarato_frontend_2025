const { test, expect } = require('@playwright/test');
const { enterDemo, watch } = require('../helpers.cjs');

test.use({ bypassCSP: true });

test('diary demo saves without a microphone and closes to patient home', async ({ context, page }) => {
  const { outside, api } = await watch(context);
  await context.addInitScript(() => {
    window.microphoneRequests = 0;
    navigator.mediaDevices.getUserMedia = () => {
      window.microphoneRequests++;
      return Promise.reject(new Error('Demo attempted to use the microphone'));
    };
  });

  await enterDemo(page, 'patient');
  const app = page.locator('flt-semantics-host');
  await app.getByRole('button', { name: 'Diari', exact: true }).click();
  await expect(app.getByText('Diari personal')).toBeVisible();
  await app.getByRole('button', { name: 'Prem per començar', exact: true }).click();
  await expect(app.getByText('Quan acabis, prem el botó per enviar.')).toBeVisible();
  await app.getByRole('button', { name: 'Atura i envia' }).click();
  await expect(app.getByText('Gravació completada!')).toBeVisible();
  expect(await page.evaluate(() => window.microphoneRequests)).toBe(0);
  await app.getByRole('button', { name: 'Tanca', exact: true }).click();
  await expect(page).toHaveURL(/#\/patient$/);
  await expect(app.getByText('Hola, Demo')).toBeVisible();
  expect(outside).toEqual([]);
  expect(api).toEqual([]);
});
