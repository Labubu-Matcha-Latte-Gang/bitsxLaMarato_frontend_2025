const { test } = require('@playwright/test');
const { checkBuild } = require('./helpers.cjs');

test('verify QA build before running qa suite', async () => {
  await checkBuild({ expectQa: true });
});
