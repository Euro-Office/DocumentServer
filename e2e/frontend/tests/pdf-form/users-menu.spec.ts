// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect } from '@playwright/test';
import {
  cleanUpStoredFiles,
  clickUserInUsersMenu,
  editorApi,
  makePlainPdf,
  openCoAuthorEditor,
  openStoredEditor,
  pdfAnnotCount,
  uniqueFileName,
  uploadStoredFile,
} from '../helpers';
import { USERS_MENU_TEST_TIMEOUT } from '../../timeouts';

const PDF = /\.pdf/;

// Remit: the users menu in the header of a co-edited PDF. A click on a
// co-author moves the view to what that co-author edits and shows the name
// label there. Only the path of a selected object is tested here, not the one
// of a text cursor.

const createdFiles: string[] = [];

test.describe('PDF editor - users menu', { tag: ['@pdf', '@regression'] }, () => {
  test.afterAll(({ browser }) => cleanUpStoredFiles(browser, createdFiles));

  test('a click on a co-author shows what the co-author edits', async ({ page, browser }) => {
    // So that a loaded server reports the slow step instead of a generic test timeout.
    test.setTimeout(USERS_MENU_TEST_TIMEOUT);
    const fileName = await uploadStoredFile(
      page,
      uniqueFileName('users-menu', 'pdf'),
      makePlainPdf(4),
    );
    createdFiles.push(fileName);

    // John Smith (uid-1) here, Mark Pottato (uid-2) in a second browser context.
    const { editorPage: john, frame } = await openStoredEditor(page, fileName, PDF, 'uid-1');
    const { context, editorPage: mark } = await openCoAuthorEditor(browser, fileName, PDF, 'uid-2');
    try {
      // The PDF editor starts in strict co-editing unless the user chose fast
      // (File > Advanced settings); only fast co-editing sends cursors.
      for (const editor of [john, mark]) {
        await editorApi(editor, (api) => api.asc_SetFastCollaborative(true));
      }

      await test.step('Mark adds a text annotation on the last page', async () => {
        await editorApi(mark, (api) => api.goToPage(3));
        await expect.poll(() => editorApi(mark, (api) => api.getCurrentPage())).toBe(3);
        // In co-editing the new annotation waits for its lock: retry until it is there.
        await expect(async () => {
          if ((await pdfAnnotCount(mark, 3)) === 0) {
            await editorApi(mark, (api) => api.AddFreeTextAnnot(0));
          }
          expect(await pdfAnnotCount(mark, 3)).toBe(1);
        }).toPass({ intervals: [1_000], timeout: 30_000 });

        // Positive control: John is on the first page.
        expect(await editorApi(john, (api) => api.getCurrentPage())).toBe(0);
      });

      await test.step('John clicks Mark in the users menu and sees his annotation', async () => {
        const label = frame.locator('.username-tip', { hasText: 'Mark Pottato' });
        // The new annotation is selected for Mark, and his selection reaches
        // John a moment later: retry the click.
        await expect(async () => {
          await clickUserInUsersMenu(frame, 'Mark Pottato');
          expect(await editorApi(john, (api) => api.getCurrentPage())).toBe(3);
          await expect(label).toBeVisible({ timeout: 1_000 });

          // The label stands in the middle half of the view.
          const view = await frame.locator('#editor_sdk').boundingBox();
          const tip = await label.boundingBox();
          expect(view && tip).toBeTruthy();
          expect(tip!.y).toBeGreaterThan(view!.y + view!.height * 0.25);
          expect(tip!.y).toBeLessThan(view!.y + view!.height * 0.75);
        }).toPass({ timeout: 30_000 });
      });
    } finally {
      await context.close();
    }
  });
});
