const { test, expect } = require('@playwright/test');
const { ready, semantics, watch } = require('../helpers.cjs');

test('the landing renders without a page error', async ({ page, context }) => {
  await watch(context);
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));

  await page.goto('/');
  await ready(page);
  await semantics(page);

  // A button in the semantics tree (the engine's placeholder is one too, outside it) proves that
  // widgets were built; no text, which needs the fonts to show.
  await expect(page.locator('flt-semantics-host').getByRole('button').first()).toBeVisible();
  expect(errors).toEqual([]);
});
