// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test, expect } from '../own-file';
import { downloadStoredFile, readDocumentText, saveAndReopen, undoButton } from '../helpers';
import { DOCUMENT_SAVED, EDITOR_CONTENT_READ } from '../../timeouts';

const TEXT = 'Euro-Office e2e edit test';

// Remit: P1 editing of a PDF form that already exists on the server — the
// `?fileName=` route. create-pdf-form and save-pdf-form cover create-new.
//
// This reads much like edit-document, and that is the point rather than an
// oversight: `fileExt=pdf` loads a different editor bundle, so the same user
// gesture has to be proven against that surface too. See edit-document.spec.ts
// for why persistence is asserted against storage rather than a reload.

test.describe(
  'PDF form editor - editing a stored file',
  { tag: ['@pdf', '@smoke', '@regression'] },
  () => {
    // Editor state only; persistence is the next test. See edit-document.spec.ts.
    test('type text into a PDF form reopened from the file list', async ({ ownFile }) => {
      const { fileName, editorPage, frame } = await ownFile.open('pdf');

      await test.step('the editor opened our stored file', async () => {
        expect(new URL(editorPage.url()).searchParams.get('fileName')).toBe(fileName);
        expect(await readDocumentText(editorPage)).toBe('');
      });

      await test.step('typed text reaches the form', async () => {
        await editorPage.keyboard.type(TEXT);
        expect(await readDocumentText(editorPage)).toBe(TEXT);
        await expect(undoButton(frame)).not.toHaveClass(/disabled/);
      });
    });

    test('an edit survives closing and reopening the PDF form', async ({ page, ownFile }) => {
      // Sized from the step timeouts inside, not the run time; see
      // edit-document.spec.ts.
      test.setTimeout(360_000);
      const { editorPage } = await ownFile.open('pdf');
      const before = await downloadStoredFile(page, editorPage.url());

      const saved = await test.step('edit the stored PDF form and close it', async () => {
        await editorPage.keyboard.type(TEXT);
        expect(await readDocumentText(editorPage)).toBe(TEXT);

        await editorPage.keyboard.press('Control+s');
        // The title loses its "*" when the editor finishes its own save step.
        // That is a browser-side flag, not a server acknowledgement, so it is a
        // step along the way and never the assertion.
        await expect(editorPage).not.toHaveTitle(/^\*/, { timeout: DOCUMENT_SAVED });
        return saveAndReopen(page, editorPage, before);
      });

      await test.step('reopening shows the edited content', async () => {
        await expect(async () => {
          await saved.frame.locator('#editor_sdk').click();
          expect(await readDocumentText(saved.editorPage)).toBe(TEXT);
        }).toPass({ timeout: EDITOR_CONTENT_READ });
      });
    });
  },
);
