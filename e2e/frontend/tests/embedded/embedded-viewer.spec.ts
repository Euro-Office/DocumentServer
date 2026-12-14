// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect, type Page } from '@playwright/test';
import {
  FIXTURE_TEXT,
  type FixtureExt,
  cleanUpStoredFiles,
  editorApi,
  uniqueFileName,
  uploadFixtureFile,
} from '../helpers';
import { searchInEmbed, waitForEmbedReady } from './embedded';

/**
 * The embedded viewer (`type: "embedded"`), the read-only viewer integrators
 * put in an iframe. Opened through the example app's Docs API page with each
 * fixture, so search can be checked against text we know is in the file.
 */
const FORMATS: { ext: FixtureExt; bundle: RegExp }[] = [
  { ext: 'docx', bundle: /documenteditor\/embed\// },
  { ext: 'xlsx', bundle: /spreadsheeteditor\/embed\// },
  { ext: 'pptx', bundle: /presentationeditor\/embed\// },
  // common/index.html sends embedded PDFs to the document editor's embed bundle.
  { ext: 'pdf', bundle: /documenteditor\/embed\// },
];

test.describe('Embedded viewer', { tag: ['@embedded', '@regression'] }, () => {
  const uploadedFiles: string[] = [];

  async function openEmbedded(page: Page, ext: FixtureExt, bundle: RegExp) {
    const fileName = await uploadFixtureFile(page, ext, uniqueFileName('embedded', ext));
    uploadedFiles.push(fileName);
    await page.goto(`/example/editor?type=embedded&fileName=${encodeURIComponent(fileName)}`);
    return waitForEmbedReady(page, bundle);
  }

  test.afterAll(({ browser }) => cleanUpStoredFiles(browser, uploadedFiles));

  for (const { ext, bundle } of FORMATS) {
    test(`opens a ${ext} without a warning and finds its text`, async ({ page }) => {
      const frame = await openEmbedded(page, ext, bundle);
      const results = await searchInEmbed(frame, FIXTURE_TEXT[ext]);
      await expect(results).toHaveText(/^[1-9]\d*\/\d+$/);
    });
  }

  // The presentation viewer has no zoom buttons, it fits the slide.
  for (const { ext, bundle } of FORMATS.slice(0, 2)) {
    test(`zooms in on a ${ext}`, async ({ page }) => {
      const frame = await openEmbedded(page, ext, bundle);
      const readZoom = () =>
        editorApi<number>(page, (api) =>
          // The word API has no zoom getter, its control holds the value.
          api.asc_getZoom ? api.asc_getZoom() : api.WordControl.m_nZoomValue,
        );
      const before = await readZoom();
      // The zoom buttons fade in while the pointer is over the document.
      await frame.locator('#editor_sdk').hover();
      await frame.locator('#id-btn-zoom-in').click();
      await expect.poll(readZoom).toBeGreaterThan(before);
    });
  }
});
