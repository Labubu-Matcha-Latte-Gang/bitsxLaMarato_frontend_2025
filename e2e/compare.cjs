// Usage:
//   DESIGN=/path/to/neurosight.html [OUT=...] [ONLY=landing] [SIZE=1440x900] [THEME=dark] [LANG=ca]
//     node compare.cjs [--measure] [--text]
const { chromium } = require('@playwright/test');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');
const states = require('./states.cjs');
const { APP, ready, semantics } = require('./helpers.cjs');

const ALL_SIZES = ['1440x900', '1366x650', '768x1024', '390x844', '360x740', '844x390'];
const MEASURE_ROLES = ['button', 'heading', 'textbox', 'link', 'checkbox', 'radio', 'switch', 'dialog', 'img'];

function parseCsvFilter(val) {
  if (!val) return null;
  return val
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

function matchesOnly(rowName, filters) {
  if (!filters || filters.length === 0) return true;
  return filters.some((f) => rowName === f || rowName.startsWith(`${f}/`) || rowName.includes(f));
}

function designHashFor(row, lang, theme) {
  const base = row.design || 'landing';
  if (base === 'landing' && lang === 'en') {
    return `landing/en/${theme}`;
  }
  const parts = base.split('/');
  if (parts.length === 1) return `${parts[0]}//${theme}`;
  if (parts.length === 2) return `${parts[0]}/${parts[1]}/${theme}`;
  return `${parts[0]}/${parts[1]}/${theme}`;
}

async function runSteps(page, steps, { isApp, width }) {
  if (!steps || steps.length === 0) return;
  const scope = isApp ? page.locator('flt-semantics-host') : page;
  for (const step of steps) {
    if (step.minWidth != null && width < step.minWidth) continue;
    if (step.maxWidth != null && width > step.maxWidth) continue;
    if (step.action === 'wait') {
      await page.waitForTimeout(step.ms || 300);
      continue;
    }
    const rawRole = step.role || 'button';
    // Plan 3.12: Flutter web exposes tabs as buttons, while design uses role=tab.
    const role = isApp && rawRole === 'tab' ? 'button' : rawRole;
    const matches = step.text
      ? scope.getByText(step.text)
      : step.label
      ? scope.getByLabel(step.label)
      : step.name
        ? scope.getByRole(role, { name: step.name })
        : scope.getByRole(role);
    const locator = step.nth != null ? matches.nth(step.nth) : matches.first();
    if (step.action === 'fill') {
      if (isApp) {
        await locator.click();
        await page.waitForTimeout(100);
      }
      await locator.fill(step.value ?? '');
    } else if (step.action === 'hover') {
      // At a share of the element's width, halfway down.
      const box = await locator.boundingBox();
      await page.mouse.move(box.x + box.width * step.at, box.y + box.height / 2);
    } else {
      await locator.click();
    }
  }
}

function tokenize(text) {
  return new Set(
    (text || '')
      .replace(/\s+/g, ' ')
      .trim()
      .split(' ')
      .map((w) => w.replace(/^[.,;:!?()"'«»“”·]+|[.,;:!?()"'«»“”·]+$/g, '').toLowerCase())
      .filter(Boolean)
  );
}

async function extractAppText(page) {
  return page.evaluate(() => {
    const nodes = Array.from(document.querySelectorAll('flt-semantics-host flt-semantics'));
    const parts = [];
    for (const el of nodes) {
      const label = el.getAttribute('aria-label');
      if (label) parts.push(label);
      for (const child of el.childNodes) {
        if (child.nodeType === 3 && child.textContent.trim()) {
          parts.push(child.textContent.trim());
        }
      }
    }
    return parts.join(' ');
  });
}

async function extractDesignText(page) {
  return page.evaluate(() => {
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        const el = node.parentElement;
        if (!el) return NodeFilter.FILTER_REJECT;
        if (el.closest('#proto, [hidden], dialog:not([open]), script, style, svg')) {
          return NodeFilter.FILTER_REJECT;
        }
        const style = getComputedStyle(el);
        if (style.display === 'none' || style.visibility === 'hidden') {
          return NodeFilter.FILTER_REJECT;
        }
        return NodeFilter.FILTER_ACCEPT;
      },
    });
    const parts = [];
    let current;
    while ((current = walker.nextNode())) {
      const t = current.textContent.trim();
      if (t) parts.push(t);
    }
    return parts.join(' ');
  });
}

async function collectNamedBoxes(page, { isApp }) {
  const scope = isApp ? page.locator('flt-semantics-host') : page;
  const boxes = [];
  for (const role of MEASURE_ROLES) {
    const effectiveRole = !isApp && role === 'button' ? 'button' : role;
    const loc = scope.getByRole(effectiveRole);
    const count = await loc.count();
    for (let i = 0; i < count; i++) {
      const item = loc.nth(i);
      const visible = await item.isVisible().catch(() => false);
      if (!visible) continue;
      const box = await item.boundingBox().catch(() => null);
      if (!box) continue;
      const name = await item
        .evaluate((el) => (el.getAttribute('aria-label') || el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim())
        .catch(() => '');
      if (!name) continue;
      boxes.push({
        role,
        name,
        width: Math.round(box.width),
        height: Math.round(box.height),
      });
    }
    if (!isApp && role === 'button') {
      const tabs = scope.getByRole('tab');
      const tCount = await tabs.count();
      for (let i = 0; i < tCount; i++) {
        const item = tabs.nth(i);
        const visible = await item.isVisible().catch(() => false);
        if (!visible) continue;
        const box = await item.boundingBox().catch(() => null);
        if (!box) continue;
        const name = await item
          .evaluate((el) => (el.getAttribute('aria-label') || el.innerText || el.textContent || '').replace(/\s+/g, ' ').trim())
          .catch(() => '');
        if (!name) continue;
        boxes.push({
          role: 'button',
          name,
          width: Math.round(box.width),
          height: Math.round(box.height),
        });
      }
    }
  }
  return boxes;
}

(async () => {
  const designPath = process.env.DESIGN;
  if (!designPath) {
    console.error('Missing DESIGN environment variable (path to the design HTML file).');
    process.exit(1);
  }
  const resolvedDesign = path.resolve(designPath);
  if (!fs.existsSync(resolvedDesign)) {
    console.error(`Design file not found at DESIGN=${resolvedDesign}`);
    process.exit(1);
  }

  const args = new Set(process.argv.slice(2));
  const doMeasure = args.has('--measure');
  const doText = args.has('--text');

  const outDir = path.resolve(process.env.OUT || path.join(__dirname, 'test-results', 'compare'));
  fs.mkdirSync(outDir, { recursive: true });

  const onlyFilter = parseCsvFilter(process.env.ONLY);
  const sizeFilter = parseCsvFilter(process.env.SIZE) || ALL_SIZES;
  const themeFilter = parseCsvFilter(process.env.THEME);
  const langFilter = parseCsvFilter(process.env.LANG);

  const selectedRows = states.filter((r) => matchesOnly(r.name, onlyFilter));
  if (selectedRows.length === 0) {
    console.error('No states matched ONLY filter.');
    process.exit(1);
  }

  const designBaseUrl = pathToFileURL(resolvedDesign).href + '?static=1#';
  const measurements = [];

  // Headless shell only; never pass channel or headed mode.
  const browser = await chromium.launch();
  try {
    for (const row of selectedRows) {
      const themes = (row.themes || ['dark']).filter((t) => !themeFilter || themeFilter.includes(t));
      const languages = (row.languages || ['ca']).filter((l) => !langFilter || langFilter.includes(l));
      const rowSizes = sizeFilter.filter((s) => !row.sizes || row.sizes.includes(s));

      for (const theme of themes) {
        for (const lang of languages) {
          for (const size of rowSizes) {
            const [width, height] = size.split('x').map(Number);
            const phone = width < 600 || height < 500;
            const slug = row.name.replace(/[^a-zA-Z0-9_-]+/g, '_');
            const prefix = `${slug}-${theme}-${lang}-${size}`;

            // 1. App screenshot
            const appContext = await browser.newContext({
              viewport: { width, height },
              isMobile: phone,
              hasTouch: phone,
              deviceScaleFactor: 1,
              reducedMotion: 'reduce',
              serviceWorkers: 'block',
            });
            const appPage = await appContext.newPage();
            await appPage.addInitScript(
              ({ role, dark, language }) => {
                if (role) sessionStorage.setItem('ns.demo', role);
                localStorage.setItem('flutter.theme_mode', JSON.stringify(dark));
                localStorage.setItem('flutter.language', JSON.stringify(language));
              },
              { role: row.role || null, dark: theme === 'dark', language: lang }
            );
            const t0 = Date.now();
            await appPage.goto(new URL(`#${row.app}`, APP).href);
            await appPage.locator('flt-glass-pane, flutter-view').first().waitFor({ state: 'attached', timeout: 90000 });
            await ready(appPage);
            await semantics(appPage);
            await runSteps(appPage, row.steps, { isApp: true, width });
            await appPage.waitForTimeout(2500);
            const appShot = path.join(outDir, `${prefix}-app.png`);
            await appPage.screenshot({ path: appShot });
            console.log(`app ${prefix} (${Date.now() - t0}ms) -> ${path.basename(appShot)}`);

            const appText = doText ? await extractAppText(appPage) : '';
            const appBoxes = doMeasure ? await collectNamedBoxes(appPage, { isApp: true }) : [];
            await appContext.close();

            // 2. Design screenshot
            const designContext = await browser.newContext({
              viewport: { width, height },
              isMobile: phone,
              hasTouch: phone,
              deviceScaleFactor: 1,
              reducedMotion: 'reduce',
              serviceWorkers: 'block',
            });
            const designPage = await designContext.newPage();
            await designPage.goto(`${designBaseUrl}${designHashFor(row, lang, theme)}`);
            await designPage.addStyleTag({ content: '#proto{display:none!important}' });
            await designPage.evaluate((t) => {
              if (typeof theme === 'function') theme(t);
              dispatchEvent(new Event('resize'));
            }, theme);
            await runSteps(designPage, row.designSteps || row.steps, { isApp: false, width });
            await designPage.waitForTimeout(1300);
            const designShot = path.join(outDir, `${prefix}-design.png`);
            await designPage.screenshot({ path: designShot });
            console.log(`design ${prefix} -> ${path.basename(designShot)}`);

            if (doText) {
              const designText = await extractDesignText(designPage);
              const dWords = tokenize(designText);
              const aWords = tokenize(appText);
              const onlyDesign = [...dWords].filter((w) => !aWords.has(w));
              const onlyApp = [...aWords].filter((w) => !dWords.has(w));
              console.log(`--text [${prefix}]`);
              console.log(`  only design (${onlyDesign.length}): ${onlyDesign.join(', ')}`);
              console.log(`  only app    (${onlyApp.length}): ${onlyApp.join(', ')}`);
            }

            if (doMeasure) {
              const designBoxes = await collectNamedBoxes(designPage, { isApp: false });
              const dMap = new Map(designBoxes.map((b) => [`${b.role}:${b.name}`, b]));
              const pairs = [];
              for (const ab of appBoxes) {
                const db = dMap.get(`${ab.role}:${ab.name}`);
                if (db) {
                  pairs.push({
                    role: ab.role,
                    name: ab.name,
                    app: { width: ab.width, height: ab.height },
                    design: { width: db.width, height: db.height },
                  });
                }
              }
              measurements.push({ state: prefix, pairs });
            }

            await designContext.close();
          }
        }
      }
    }

    if (doMeasure) {
      const measurePath = path.join(outDir, 'measure.json');
      fs.writeFileSync(measurePath, JSON.stringify(measurements, null, 2));
      console.log(`Saved measurements to ${measurePath}`);
    }
  } finally {
    await browser.close();
  }
})();
