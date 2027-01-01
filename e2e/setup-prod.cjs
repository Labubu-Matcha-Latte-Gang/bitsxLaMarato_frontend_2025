const { test } = require('@playwright/test');
const { checkBuild } = require('./helpers.cjs');

test('verify production build before running prod suite', async () => {
  await checkBuild({ expectQa: false });
});
