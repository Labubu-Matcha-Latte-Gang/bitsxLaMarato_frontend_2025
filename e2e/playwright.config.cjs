const { defineConfig } = require('@playwright/test');
const { APP } = require('./helpers.cjs');

// Never set a `channel` (chrome, msedge) or run headed: only the bundled headless shell.
// A fresh profile of an installed browser can lock the machine's owner out of Windows.
module.exports = defineConfig({
  globalSetup: './helpers.cjs',
  // prod runs against the production build, qa against the build with QA=true and DEMO_NOW.
  projects: [
    { name: 'prod', testDir: './prod' },
    { name: 'qa', testDir: './qa' },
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
