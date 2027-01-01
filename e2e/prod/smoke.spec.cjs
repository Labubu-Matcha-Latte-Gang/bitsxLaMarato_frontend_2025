const { test, expect } = require('@playwright/test');
const { ready, semantics, watch } = require('../helpers.cjs');

test('the landing renders without a page error', async ({ page, context }) => {
  await watch(context);
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  // The engine fetches Roboto from here when the bundled family of that name is missing.
  const roboto = [];
  context.on('request', (request) => {
    if (new URL(request.url()).pathname.includes('/font-fallback/roboto')) roboto.push(request.url());
  });

  await page.goto('/');
  await ready(page);
  await semantics(page);

  // A button in the semantics tree (the engine's placeholder is one too, outside it) proves that
  // widgets were built.
  await expect(page.locator('flt-semantics-host').getByRole('button').first()).toBeVisible();
  // Fonts are asked for after the first frame.
  await page.waitForTimeout(5000);
  expect(errors).toEqual([]);
  expect(roboto).toEqual([]);
});

// Flutter web does not report this preference itself; the app marks on the page what calm() says.
test('the app is calm under reduced motion and follows a change', async ({ page, context }) => {
  await watch(context);
  await page.goto('/');
  await ready(page);
  const html = page.locator('html');
  await expect(html).toHaveAttribute('data-calm', 'true');
  await page.emulateMedia({ reducedMotion: 'no-preference' });
  await expect(html).toHaveAttribute('data-calm', 'false');
});

test('the app sets html lang from saved language and enables semantics on start', async ({ page, context }) => {
  await watch(context);
  await page.addInitScript(() => localStorage.setItem('flutter.language', '"en"'));
  await page.goto('/');
  await ready(page);
  await expect(page.locator('html')).toHaveAttribute('lang', 'en');
  await expect(page.locator('flt-semantics-host').getByRole('button').first()).toBeVisible();
});

// Only the landing is translated: every other screen is Catalan, whatever was chosen there.
test('html lang is the language of the text on screen', async ({ page, context }) => {
  await watch(context);
  await page.addInitScript(() => localStorage.setItem('flutter.language', '"en"'));
  const html = page.locator('html');
  const host = page.locator('flt-semantics-host');
  await page.goto('/#/auth');
  await ready(page);
  await expect(host.getByRole('button', { name: 'Demo pacient' })).toBeVisible();
  await expect(html).toHaveAttribute('lang', 'ca');

  await page.goto('/#/');
  await expect(html).toHaveAttribute('lang', 'en');
  await host.getByRole('button', { name: /Patient demo/ }).first().click();
  await expect(page).toHaveURL(/#\/patient$/);
  await expect(html).toHaveAttribute('lang', 'ca');
  await page.goto('/#/parla');
  await expect(html).toHaveAttribute('lang', 'en');
  // A dialog of the landing is the landing's.
  await host.getByRole('button', { name: 'See the nine metrics' }).click();
  await expect(host.getByRole('button', { name: 'Close' })).toBeVisible();
  await expect(html).toHaveAttribute('lang', 'en');
  await page.keyboard.press('Escape');
  await page.goto('/#/auth');
  await expect(html).toHaveAttribute('lang', 'ca');
  // Back on the landing it is English again.
  await page.goBack();
  await expect(html).toHaveAttribute('lang', 'en');
});
