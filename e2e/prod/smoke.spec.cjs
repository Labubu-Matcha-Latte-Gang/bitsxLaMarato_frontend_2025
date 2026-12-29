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
