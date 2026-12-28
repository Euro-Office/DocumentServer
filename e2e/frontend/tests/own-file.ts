// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { test as base, expect, type FrameLocator, type Page } from '@playwright/test';
import {
  type FixtureExt,
  cleanUpStoredFiles,
  openNewEditor,
  openStoredEditor,
  testFileName,
  uploadBlankFile,
  uploadFile,
  uploadFixtureFile,
} from './helpers';

export { expect };

const URL_EXT: Record<FixtureExt, RegExp> = {
  docx: /\.docx/,
  xlsx: /\.xlsx/,
  pptx: /\.pptx/,
  pdf: /\.pdf/,
};

interface CreateOptions {
  /**
   * `blank` (default) is an empty document; `fixture` holds FIXTURE_TEXT; a
   * Buffer is a document the test made itself.
   */
  content?: 'blank' | 'fixture' | Buffer;
  /** Tells apart several files of one test, e.g. `keep` and `remove`. */
  label?: string;
}

export interface OpenFile {
  fileName: string;
  editorPage: Page;
  frame: FrameLocator;
}

/**
 * A test's own files. Every file is named after the test (see testFileName),
 * opened by that name, and deleted when the test ends, pass or fail. No two
 * tests can ever open the same file, which is what makes parallel workers safe:
 * the create-new route hands out `new (N).ext`, the lowest free name, to
 * whoever asks next.
 */
export interface OwnFile {
  /** Upload a file named after the test and return the name it is stored under. */
  create(ext: FixtureExt, options?: CreateOptions): Promise<string>;
  /** create(), then open that file in the editor from the file list. */
  open(ext: FixtureExt, options?: CreateOptions): Promise<OpenFile>;
  /**
   * For tests about the create-new route itself, where the app names the file.
   * Opens a new file the way a user does and deletes exactly that file when the
   * worker is done (see the `generatedFiles` fixture for why not sooner).
   */
  openNew(selector: string, urlExt: RegExp): Promise<OpenFile>;
  /** Hand over a file the app named itself, read off an editor tab's URL, to be deleted. */
  track(editorPage: Page): string;
}

export const test = base.extend<{ ownFile: OwnFile }, { generatedFiles: string[] }>({
  // Names the app generated itself. Deleting `new (3).docx` hands the name to
  // the next create-new, possibly while docservice is still writing the first
  // file back, so these are only removed once the worker has no tests left.
  generatedFiles: [
    async ({ browser }, use) => {
      const names: string[] = [];
      await use(names);
      await cleanUpStoredFiles(browser, names);
    },
    { scope: 'worker' },
  ],

  ownFile: async ({ page, browser, generatedFiles }, use, testInfo) => {
    const uploaded: string[] = [];

    const create: OwnFile['create'] = async (ext, { content = 'blank', label } = {}) => {
      const name = testFileName(testInfo.title, ext, label);
      const stored = Buffer.isBuffer(content)
        ? await uploadFile(page, ext, name, content)
        : content === 'fixture'
          ? await uploadFixtureFile(page, ext, name)
          : await uploadBlankFile(page, ext, name);
      uploaded.push(stored);
      return stored;
    };

    const track = (editorPage: Page) => {
      const fileName = new URL(editorPage.url()).searchParams.get('fileName');
      if (!fileName)
        throw new Error(`Editor URL carries no fileName parameter: ${editorPage.url()}`);
      generatedFiles.push(fileName);
      return fileName;
    };

    await use({
      create,
      open: async (ext, options) => {
        const fileName = await create(ext, options);
        return { fileName, ...(await openStoredEditor(page, fileName, URL_EXT[ext])) };
      },
      openNew: async (selector, urlExt) => {
        // Tracked as soon as the tab has the file's name, so the file is deleted
        // even if the editor then fails to open.
        let fileName = '';
        const opened = await openNewEditor(page, selector, urlExt, (tab) => {
          fileName = track(tab);
        });
        return { fileName, ...opened };
      },
      track,
    });

    await cleanUpStoredFiles(browser, uploaded);
  },
});
