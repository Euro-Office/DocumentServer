// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect, type Page } from '@playwright/test';
import AxeBuilder from '@axe-core/playwright';
import { openNewEditor } from './helpers';

const WCAG_TAGS = ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa', 'wcag22aa'];

// Report only until baselines land: the summary is attached to the Playwright report.
// Tagged @a11y, so only runs with E2E_A11Y=1 (see playwright.config.ts).
async function scan(page: Page, name: string) {
  const { violations } = await new AxeBuilder({ page }).withTags(WCAG_TAGS).analyze();
  const summary = violations.map((v) => ({
    id: v.id,
    impact: v.impact,
    help: v.help,
    nodes: v.nodes.length,
    targets: v.nodes.slice(0, 5).map((n) => n.target.join(' >> ')),
  }));
  await test.info().attach(`a11y-${name}`, {
    body: JSON.stringify(summary, null, 2),
    contentType: 'application/json',
  });
}

for (const [editor, ext, tag] of [
  ['word', /\.docx/, '@document'],
  ['cell', /\.xlsx/, '@spreadsheet'],
  ['slide', /\.pptx/, '@presentation'],
] as const) {
  test(`Accessibility - ${editor} editor`, { tag: [tag, '@a11y'] }, async ({ page }) => {
    const { editorPage, frame } = await openNewEditor(page, `a.try-editor.${editor}`, ext);
    await scan(editorPage, `${editor}-toolbar`);

    const fileTab = frame.locator('a[role="tab"]#file');
    await expect(fileTab).toBeVisible();
    await fileTab.click();
    await expect(frame.locator('#file-menu-panel')).toBeVisible();
    await scan(editorPage, `${editor}-filemenu`);
  });
}
