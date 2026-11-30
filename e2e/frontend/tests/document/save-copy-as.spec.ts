// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect } from '@playwright/test';
import { openNewEditor, newFileLink } from '../helpers';
import { EDITOR_CONTENT_READ } from '../../timeouts';

// File > Save Copy As converts the document on the server and hands the
// integrator a URL to the copy through onRequestSaveAs, which the example page
// posts to /example/create. In 9.3.8-rc.1 writing the DOCX copy threw in the
// browser, so no URL was handed over and the editor showed a warning instead
// (DocumentServer#556).
const FORMATS = [
  { ext: 'docx', magic: 'PK' },
  { ext: 'pdf', magic: '%PDF' },
];

test.describe('Document editor - save a copy', { tag: ['@document', '@regression'] }, () => {
  for (const { ext, magic } of FORMATS) {
    test(`Save Copy As hands the integrator a downloadable ${ext.toUpperCase()}`, async ({
      page,
    }) => {
      const { editorPage, frame } = await openNewEditor(page, newFileLink('docx'), /\.docx/);

      // Stand in for the integrator: answer /example/create here, so nothing
      // lands in the shared file store and the example's fetch rules don't matter.
      await editorPage.route('**/example/create', (route) => route.fulfill({ json: {} }));

      // The File tab ignores clicks until the editor's deferred scripts are
      // loaded, so the click is retried until the menu opens.
      // A click on the open tab closes the menu again, so only click while closed.
      const saveCopy = frame.locator('#fm-btn-save-copy');
      await expect(async () => {
        if (!(await saveCopy.isVisible())) await frame.locator('a[data-tab="file"]').click();
        await expect(saveCopy).toBeVisible({ timeout: 1_000 });
      }).toPass({ timeout: EDITOR_CONTENT_READ });
      await saveCopy.click();
      const saveAs = editorPage.waitForRequest('**/example/create', { timeout: 30_000 });
      await frame.locator(`#panel-savecopy .btn-doc-format:has(.svg-format-${ext})`).click();

      const { title, url } = (await saveAs).postDataJSON();
      expect(title).toMatch(new RegExp(`\\.${ext}$`));

      const copy = await editorPage.request.get(url);
      expect(copy.status()).toBe(200);
      expect((await copy.body()).subarray(0, magic.length).toString()).toBe(magic);

      await expect(frame.locator('.asc-window.alert')).toHaveCount(0);
    });
  }
});
