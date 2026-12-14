/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { test as base } from '@playwright/test';
import { cleanUpStoredFiles } from '../../tests/helpers';

export { expect } from '@playwright/test';

/**
 * `test` for the spreadsheet specs, with an `ownFiles` fixture: the names of the
 * files a test created (openOwnSpreadsheet adds each one). When the test ends,
 * pass or fail, the fixture closes every tab the test opened so docservice
 * writes the document back, waits for the stored file to stop changing, and
 * deletes it, so "Your documents" is left as it was found.
 *
 * Deleting after every test, rather than once per spec, is safe here because
 * each file has a name of our own (see openOwnSpreadsheet): a name released by
 * a delete is never handed to another test. The existing specs wait until the
 * whole spec is done because their files come from the create-new route, which
 * reuses names.
 */
export const test = base.extend<{ ownFiles: string[] }>({
  ownFiles: async ({ page, browser }, use) => {
    const files: string[] = [];
    await use(files);
    try {
      await Promise.all(
        page
          .context()
          .pages()
          // A tab the test already closed is fine; any other failure to close is not.
          .map((tab) =>
            tab.close().catch((error: Error) => {
              if (!/has been closed/.test(error.message)) throw error;
            }),
          ),
      );
    } finally {
      // The uploaded files are deleted even when a tab could not be closed.
      await cleanUpStoredFiles(browser, files);
    }
  },
});
