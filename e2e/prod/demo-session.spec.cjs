const { test, expect } = require('@playwright/test');
const { ready, watch, enterDemo } = require('../helpers.cjs');

// Plan 3.4: bypass CSP here so Playwright's request listener sees any outside request.
test.use({ bypassCSP: true });

// The pictures of the old landing's team section; the list empties when the new landing replaces it.
const ALLOWED_GITHUB = [96847443, 145404641, 118774478, 72881364]
  .map((id) => `https://avatars.githubusercontent.com/u/${id}?s=200`);

for (const role of ['doctor', 'patient']) {
  test(`${role} demo stays in memory, survives reload, calls no API and clears on sign out`, async ({ page, context }) => {
    const { outside, api } = await watch(context);

    await enterDemo(page, role);

    const logoutButton = page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' });
    await expect(logoutButton).toBeVisible();
    await expect.poll(() =>
      page.evaluate(() => ({
        session: Object.entries(sessionStorage),
        localKeys: Object.keys(localStorage),
      }))
    ).toEqual({
      session: [['ns.demo', role]],
      localKeys: expect.any(Array),
    });

    let storage = await page.evaluate(() => ({
      session: Object.entries(sessionStorage),
      localKeys: Object.keys(localStorage),
    }));
    expect(storage.localKeys.filter((k) => k !== 'flutter.theme_mode')).toEqual([]);

    if (role === 'patient') {
      // Reloading '/' opens '/activities' in patient demo; verify it stays in the demo,
      // then return to PatientMenuPage via enterDemo to sign out with 'Tancar sessió'.
      await page.reload();
      await ready(page);
      await expect(
        page.locator('flt-semantics-host').getByRole('button', { name: 'Obrir filtres' })
      ).toBeVisible();

      storage = await page.evaluate(() => ({
        session: Object.entries(sessionStorage),
        localKeys: Object.keys(localStorage),
      }));
      expect(storage.session).toEqual([['ns.demo', 'patient']]);
      expect(storage.localKeys.filter((k) => k !== 'flutter.theme_mode')).toEqual([]);

      await enterDemo(page, 'patient');
      await expect(logoutButton).toBeVisible();
    } else {
      await page.reload();
      await ready(page);
      await expect(logoutButton).toBeVisible();
    }

    await logoutButton.click();
    await page.locator('flt-semantics-host').getByRole('button', { name: 'Tancar sessió' }).click();
    await expect(
      page.locator('flt-semantics-host').getByRole('button', { name: "ENTRA A L'APP" })
    ).toBeVisible();

    storage = await page.evaluate(() => ({
      session: Object.entries(sessionStorage),
      localKeys: Object.keys(localStorage),
    }));
    expect(storage.session).toEqual([]);
    expect(storage.localKeys.filter((k) => k !== 'flutter.theme_mode')).toEqual([]);
    expect(outside.filter((url) => !ALLOWED_GITHUB.includes(url))).toEqual([]);
    expect(api).toEqual([]);
  });
}
