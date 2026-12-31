const { test, expect } = require('@playwright/test');
const { enterDemo, watch } = require('../helpers.cjs');

test.use({ bypassCSP: true });

test('daily demo records a sample transcript without requesting the microphone', async ({ context, page }) => {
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
  await app.getByRole('button', { name: 'Prem per començar', exact: true }).click();
  await expect(app.getByText('Quan acabis, prem el botó per enviar.')).toBeVisible();
  await app.getByRole('button', { name: 'Atura i envia' }).click();
  await expect(app.getByText('Resposta enregistrada!')).toBeVisible();
  await expect(app.getByText(/Avui em sento força bé/)).toBeVisible();
  expect(await page.evaluate(() => window.microphoneRequests)).toBe(0);
  expect(outside).toEqual([]);
  expect(api).toEqual([]);
});
