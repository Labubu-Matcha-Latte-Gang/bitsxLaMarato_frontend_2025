// The clicks and typing of a row of states.cjs, in the app or in the design.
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

module.exports = { runSteps };
