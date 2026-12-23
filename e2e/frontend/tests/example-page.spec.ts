/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { test, expect } from './own-file';
import { EDITOR_IFRAME_ATTACH, EDITOR_LOAD } from '../timeouts';

const EXAMPLE_PATH = '/example/';

const EDITOR_TYPES = [
  { label: 'Document', selector: 'a.try-editor.word', fileExt: 'docx', tag: '@document' },
  { label: 'Spreadsheet', selector: 'a.try-editor.cell', fileExt: 'xlsx', tag: '@spreadsheet' },
  { label: 'Presentation', selector: 'a.try-editor.slide', fileExt: 'pptx', tag: '@presentation' },
] as const;

test.describe('Example page - Create new', { tag: '@regression' }, () => {
  test.beforeEach(async ({ page }) => {
    await page.goto(EXAMPLE_PATH);
    await expect(page).toHaveTitle(/ONLYOFFICE|euro-office/i);
  });

  for (const editor of EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(`Create new ${editor.label}`, { tag: editor.tag }, async ({ page, ownFile }) => {
      // Register the new-tab handler BEFORE clicking so the event is not missed
      const newPagePromise = page.context().waitForEvent('page');

      await page.locator(editor.selector).click();

      const editorPage = await newPagePromise;

      // The page opens as about:blank then navigates to the editor URL.
      // Wait for the URL to match the editor route before asserting content.
      await editorPage.waitForURL(/\/example\/editor/);
      // The app named this file; hand it over so it is deleted after the run,
      // whatever the checks below find.
      ownFile.track(editorPage);
      await editorPage.waitForLoadState('domcontentloaded');

      // 1. URL contains the correct file extension in the fileName param
      await expect(editorPage).toHaveURL(new RegExp(`\\.${editor.fileExt}`));

      // 2. DocsAPI replaces the #iframeEditor mount point with an <iframe name="frameEditor">.
      //    Assert that iframe is present and its src points to the document editor app.
      const editorIframe = editorPage.locator('iframe[name="frameEditor"]');
      await expect(editorIframe).toBeAttached({ timeout: EDITOR_IFRAME_ATTACH });
      await expect(editorIframe).toHaveAttribute(
        'src',
        /documenteditor|spreadsheeteditor|presentationeditor/,
      );

      // 3. Wait for the file to finish loading inside the editor iframe.
      //    The loading mask (#loading-mask) is removed from the DOM once ready.
      const frame = editorPage.frameLocator('iframe[name="frameEditor"]');
      await expect(frame.locator('#loading-mask')).toBeHidden({ timeout: EDITOR_LOAD });

      // 4. Verify the Insert tab is clickable and becomes active.
      const insertTab = frame.locator('a[data-tab="ins"]');
      await insertTab.click();
      await expect(frame.locator('li.ribtab:has(a[data-tab="ins"])')).toHaveClass(/active/);

      // 5. Verify the View tab is clickable and becomes active.
      const viewTab = frame.locator('a[data-tab="view"]');
      await viewTab.click();
      await expect(frame.locator('li.ribtab:has(a[data-tab="view"])')).toHaveClass(/active/);

      // 6. Verify typing into the editor works.
      //    Click the Home tab first to return to the editing surface, then click
      //    the canvas area and type. A successful keystroke enables the undo button.
      await frame.locator('a[data-tab="home"]').click();
      await frame.locator('#editor_sdk').click();
      await editorPage.keyboard.type('Hello');
      await expect(frame.locator('#slot-btn-undo button').first()).not.toHaveClass(/disabled/, {
        timeout: 5_000,
      });
    });
  }
});
