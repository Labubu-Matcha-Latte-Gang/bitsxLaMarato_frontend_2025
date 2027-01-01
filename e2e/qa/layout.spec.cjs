// Every state of states.cjs at the six sizes in both themes (plan T48). Needs the QA build.
// Text cut inside a widget and text at 200% are checked by test/layout_test.dart: a
// release build reports no overflow.
const { test, expect } = require('@playwright/test');
const states = require('../states.cjs');
const { APP, ready, semantics, watch } = require('../helpers.cjs');
const { runSteps } = require('../steps.cjs');

const SIZES = ['1440x900', '1366x650', '768x1024', '390x844', '360x740', '844x390'];

// Where the design itself gives less than 44 px. Each is named here and in the
// report of T48; nothing else may be smaller.
const SMALL = [
  // Spec 7.7: Wordle keys and Sudoku cells on phones. At 768x1024 the design's
  // keys of the two long rows are 35 and 40 px wide too (measured with compare.cjs).
  { state: /^wordle/, name: /^[A-Z](,|$)/, at: (w, h) => w <= 768 || h < 500 },
  { state: /^sudoku/, name: /^Fila \d/, at: (w, h) => w < 600 || h < 500 },
  // The design stretches the name's link over its whole row, as the app's row
  // takes the press; only the node a screen reader is given is the name.
  { state: /^doctor/, name: /^(Demo Pacient|Pere Fictici|Maria Exemple|Joan Mostra)$/, at: () => true },
];

/** What is wrong with the semantics tree of [page]: names, headings, sizes, the sides. */
const inspect = (page) => page.evaluate(() => {
  const host = document.querySelector('flt-semantics-host');
  const named = (e) => (e.getAttribute('aria-label') || e.textContent || '').replace(/\s+/g, ' ').trim();
  const sideways = (e) => {
    for (let p = e.parentElement; p && p !== host; p = p.parentElement) {
      if (/scroll|auto/.test(getComputedStyle(p).overflowX)) return true;
    }
    return false;
  };
  // A node cut by its scroller's edge reports less than its size.
  const clipped = (e, r) => {
    for (let p = e.parentElement; p && p !== host; p = p.parentElement) {
      if (!/scroll|auto/.test(getComputedStyle(p).overflowY)) continue;
      const box = p.getBoundingClientRect();
      if (r.top <= box.top + 1 || r.bottom >= box.bottom - 1) return true;
    }
    return false;
  };
  const faults = { unnamed: [], small: [], outside: [] };
  const controls = host.querySelectorAll(
    '[role=button],[role=link],[role=checkbox],[role=switch],[role=radio],a,input,textarea');
  for (const e of controls) {
    const r = e.getBoundingClientRect();
    if (!r.width || !r.height) continue;
    const name = named(e);
    const what = `${e.getAttribute('role') || e.tagName.toLowerCase()} "${name.slice(0, 60)}" ` +
      `${Math.round(r.width)}x${Math.round(r.height)} at ${Math.round(r.x)},${Math.round(r.y)}`;
    if (!name) faults.unnamed.push(what);
    // Only what is whole on the screen: a scrolled-off part makes the node smaller.
    const whole = r.top > 1 && r.left >= 0 && r.bottom < innerHeight - 1 && r.right <= innerWidth;
    if (whole && !clipped(e, r) && (r.width < 43.5 || r.height < 43.5)) faults.small.push({ name, what });
    if ((r.left < -1 || r.right > innerWidth + 1) && !sideways(e)) faults.outside.push(what);
  }
  return {
    ...faults,
    headings: host.querySelectorAll('[role=heading],h1,h2,h3,h4,h5,h6').length,
    scrollsSideways: document.scrollingElement.scrollWidth > innerWidth,
  };
});

/** Opens [row] as a visitor of this size and theme finds it. */
async function visit(browser, row, size, theme) {
  const [width, height] = size.split('x').map(Number);
  const phone = width < 600 || height < 500;
  const context = await browser.newContext({
    viewport: { width, height },
    isMobile: phone,
    hasTouch: phone,
    reducedMotion: 'reduce',
    serviceWorkers: 'block',
  });
  await watch(context);
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', (error) => errors.push(error.message));
  page.on('console', (message) => {
    // The QA build says its marker, and a failing state may say why.
    if (message.type() === 'error') errors.push(message.text());
  });
  await page.addInitScript(({ role, dark }) => {
    if (role) sessionStorage.setItem('ns.demo', role);
    localStorage.setItem('flutter.theme_mode', JSON.stringify(dark));
  }, { role: row.role, dark: theme === 'dark' });
  await page.goto(new URL(`#${row.app}`, APP).href);
  await ready(page);
  await semantics(page);
  await runSteps(page, row.steps, { isApp: true, width });
  await page.waitForTimeout(1500);
  return { context, page, errors };
}

test.describe.configure({ mode: 'parallel' });

for (const row of states) {
  test(`${row.name}: names, headings, targets and sides`, async ({ browser }) => {
    test.setTimeout(600000);
    const faults = [];
    for (const theme of row.themes) {
      for (const size of SIZES) {
        if (row.sizes && !row.sizes.includes(size)) continue;
        const { context, page, errors } = await visit(browser, row, size, theme);
        const found = await inspect(page);
        const [w, h] = size.split('x').map(Number);
        const small = found.small.filter(({ name }) =>
          !SMALL.some((s) => s.state.test(row.name) && s.name.test(name) && s.at(w, h)));
        const at = (kind, what) => faults.push(`${theme} ${size} ${kind}: ${what}`);
        for (const what of found.unnamed) at('no name', what);
        for (const { what } of small) at('under 44 px', what);
        for (const what of found.outside) at('off the side', what);
        if (found.scrollsSideways) at('page', 'scrolls sideways');
        if (!found.headings) at('page', 'no heading');
        for (const what of errors) at('error', what);
        await context.close();
      }
    }
    // Also said at once: a run that is stopped keeps what it found.
    if (faults.length) console.log(`FAULTS ${row.name}\n${faults.join('\n')}`);
    expect(faults).toEqual([]);
  });

  // The recording and the loading states move by design.
  if (/(^|\/)(rec|loading)$/.test(row.name)) continue;
  test(`${row.name}: nothing moves under reduced motion`, async ({ browser }) => {
    const size = row.sizes ? row.sizes[row.sizes.length - 1] : '390x844';
    const { context, page } = await visit(browser, row, size, 'dark');
    await page.waitForTimeout(1000);
    const first = await page.screenshot();
    await page.waitForTimeout(1000);
    const second = await page.screenshot();
    expect(first.equals(second), 'two frames one second apart are equal').toBe(true);
    await context.close();
  });
}
