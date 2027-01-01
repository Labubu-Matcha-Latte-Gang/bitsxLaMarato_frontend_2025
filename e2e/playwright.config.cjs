const { defineConfig } = require('@playwright/test');
const { APP } = require('./helpers.cjs');

// Never set a `channel` (chrome, msedge) or run headed: only the bundled headless shell.
// A fresh profile of an installed browser can lock the machine's owner out of Windows.
module.exports = defineConfig({
  // prod runs against the production build, qa against the build with QA=true and DEMO_NOW.
  // Each project verifies its own build through a setup dependency so prod rejects QA builds and qa rejects prod builds.
  projects: [
    { name: 'setup-prod', testDir: '.', testMatch: 'setup-prod.cjs' },
    { name: 'setup-qa', testDir: '.', testMatch: 'setup-qa.cjs' },
    { name: 'prod', testDir: './prod', dependencies: ['setup-prod'] },
    { name: 'qa', testDir: './qa', dependencies: ['setup-qa'] },
  ],
  testMatch: '*.spec.cjs',
  timeout: 120000,
  workers: 1,
  reporter: 'list',
  expect: { timeout: 30000 },
  use: {
    baseURL: APP,
    viewport: { width: 390, height: 844 },
    hasTouch: true,
    isMobile: true,
    serviceWorkers: 'block',
    contextOptions: { reducedMotion: 'reduce' },
    actionTimeout: 30000,
  },
});
