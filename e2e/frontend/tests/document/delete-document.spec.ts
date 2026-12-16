// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect } from '../own-file';
import { storedFileDeleteButton, storedFileRow } from '../helpers';
import { describeStoredFileDeletion } from '../stored-file-delete.suite';

describeStoredFileDeletion({
  label: 'Document',
  noun: 'document',
  ext: 'docx',
  rowClass: 'word',
  tag: '@document',
});

test.describe(
  'Document - deleting one of several stored files',
  { tag: ['@document', '@smoke', '@regression'] },
  () => {
    test('deleting one document leaves the others in place', async ({ page, ownFile }) => {
      // Both named after this test, and both removed when it ends: the fixture
      // deletes the one it keeps, and skips the one the test deleted itself.
      const keptFile = await ownFile.create('docx', { label: 'keep' });
      const deletedFile = await ownFile.create('docx', { label: 'remove' });

      await page.goto('/example/');
      await expect(storedFileRow(page, keptFile)).toHaveCount(1);
      await expect(storedFileRow(page, deletedFile)).toHaveCount(1);

      await storedFileDeleteButton(page, deletedFile).click();

      // Only the targeted row goes. Without this, a delete that wiped the whole
      // store would still pass the single-file test.
      await expect(storedFileRow(page, deletedFile)).toHaveCount(0);
      await expect(storedFileRow(page, keptFile)).toHaveCount(1);

      await page.reload();
      await expect(storedFileRow(page, keptFile)).toHaveCount(1);
    });
  },
);
