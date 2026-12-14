/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { randomUUID } from 'crypto';
import { readFile } from 'fs/promises';
import { join } from 'path';
import { FrameLocator, Page, expect, test } from '@playwright/test';
import { editorApi, openStoredEditor } from '../../tests/helpers';

export const XLSX = /\.xlsx/;

const XLSX_MIME = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/**
 * A name built from the running test's title, e.g.
 * `percent-formatting-changes-th-1a2b3c4d.xlsx`. The title says what
 * the file is for, and the random suffix tells runs apart in server logs.
 */
function ownFileName(title = test.info().title): string {
  const slug = title
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
    .slice(0, 30)
    .replace(/-+$/, '');
  return `${slug || 'spreadsheet'}-${randomUUID().slice(0, 8)}.xlsx`;
}

/**
 * Give the running test its own empty workbook and open it.
 *
 * Why this uploads a file instead of using the app's create-new link:
 *  - The app names new files itself (`new (3).xlsx`) and always hands out the
 *    lowest free number, so a name freed by a deleted file can go straight to a
 *    test in another parallel worker. A name we choose is never handed to
 *    anybody else. (uploadStoredFile in tests/helpers.ts does the same for the
 *    delete specs, for the same reason.)
 *  - The name is built from the test title, so "Your documents" and the server
 *    logs show which test a file belongs to.
 *  - File > Rename is no substitute: it changes only the title the editor
 *    shows, not the stored name, and it is unreliable with several editors open.
 *  - Creating a file from the app is already covered by create-spreadsheet.spec.ts.
 * The upload is only setup. The test still opens the file in the editor, so
 * what it checks is unchanged.
 *
 * The name is pushed onto `ownFiles`; the fixture in test.ts deletes the file after the test.
 */
export async function openOwnSpreadsheet(page: Page, ownFiles: string[]) {
  const buffer = await readFile(join(__dirname, '..', '..', 'fixtures', 'blank.xlsx'));
  const response = await page.request.post('/example/upload', {
    multipart: { uploadedFile: { name: ownFileName(), mimeType: XLSX_MIME, buffer } },
  });
  expect(response.ok(), 'upload of the blank workbook failed').toBe(true);
  const { filename } = (await response.json()) as { filename: string };
  ownFiles.push(filename);

  const { editorPage, frame } = await openStoredEditor(page, filename, XLSX);
  return { editorPage, frame, fileName: filename };
}

/** A toolbar button by its slot id, e.g. `percents` for #slot-btn-percents. */
export const toolbarButton = (frame: FrameLocator, slot: string) =>
  frame.locator(`#slot-btn-${slot} button, button#slot-btn-${slot}`).first();

/**
 * Rename the active sheet. Test setup only: the editor offers no stable handle
 * for the sheet tab's rename box, and what the tests check is what the sheet's
 * new name does to other features, not the rename itself.
 */
export const renameSheet = (editorPage: Page, name: string) =>
  editorApi(
    editorPage,
    new Function('api', `api.asc_renameWorksheet(${JSON.stringify(name)});`) as (
      api: unknown,
    ) => void,
  );
