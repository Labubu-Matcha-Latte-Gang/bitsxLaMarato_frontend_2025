const { test, expect } = require('@playwright/test');
const { APP } = require('../helpers.cjs');

test('QA main.dart.js includes the QA marker', async () => {
  const res = await fetch(new URL('main.dart.js', APP));
  expect(res.ok).toBe(true);
  const js = await res.text();
  expect(js).toContain('ns-qa-marker');
});
