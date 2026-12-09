/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { createHash, randomUUID } from 'crypto';
import { readFile } from 'fs/promises';
import { join } from 'path';
import { APIRequestContext, Browser, FrameLocator, Page, expect } from '@playwright/test';
import { DEFAULT_BASE_URL } from '../constants';
import {
  DOCUMENT_SAVED,
  EDITOR_IFRAME_ATTACH,
  EDITOR_LOAD,
  STORED_FILE_POLL_INTERVAL,
  STORED_FILE_SAVED,
} from '../timeouts';

const EDITOR_IFRAME = 'iframe[name="frameEditor"]';

/**
 * Wait until a freshly opened editor tab has reached the editor route and the
 * document inside the iframe has finished loading, then focus the editing
 * surface. Returns a frameLocator scoped to the editor iframe.
 */
async function waitForEditorReady(editorPage: Page, urlExt: RegExp) {
  await editorPage.waitForURL(/\/example\/editor/);
  await editorPage.waitForLoadState('domcontentloaded');
  await expect(editorPage).toHaveURL(urlExt);

  const editorIframe = editorPage.locator(EDITOR_IFRAME);
  await expect(editorIframe).toBeAttached({ timeout: EDITOR_IFRAME_ATTACH });

  const frame = editorPage.frameLocator(EDITOR_IFRAME);
  await expect(frame.locator('#loading-mask')).toBeHidden({ timeout: EDITOR_LOAD });

  await frame.locator('#editor_sdk').click();
  return frame;
}

/**
 * Open the example page, click a link that opens an editor in a new tab, and
 * wait until that editor is ready. Returns the editor tab and a frameLocator
 * scoped to the editor iframe.
 */
async function openEditorFromLink(page: Page, selector: string, urlExt: RegExp) {
  await expect(page).toHaveTitle(/ONLYOFFICE|euro-office/i);

  const newPagePromise = page.context().waitForEvent('page');
  await page.locator(selector).click();
  const editorPage = await newPagePromise;

  const frame = await waitForEditorReady(editorPage, urlExt);
  return { editorPage, frame };
}

/**
 * Open the example page, create a new document of the requested type, and wait
 * until the editor iframe has finished loading. Returns the editor tab (a new
 * page) and a frameLocator scoped to the editor iframe.
 */
export async function openNewEditor(page: Page, selector: string, urlExt: RegExp) {
  await page.goto('/example/');
  return openEditorFromLink(page, selector, urlExt);
}

/**
 * Open a file that is already in the "Your documents" list, by name, and wait
 * until the editor is ready. This is the stored-file route (`?fileName=`), as
 * opposed to the create-new route (`?fileExt=`) that openNewEditor takes.
 * `userId` picks the user of the example app (`uid-1`, `uid-2`, ...), so that
 * two contexts can open one file as two co-authors.
 */
export async function openStoredEditor(
  page: Page,
  fileName: string,
  urlExt: RegExp,
  userId?: string,
) {
  await page.goto('/example/');
  if (userId) await page.locator('#user').selectOption(userId);
  return openEditorFromLink(page, storedFileLinkSelector(fileName), urlExt);
}

/**
 * Open a stored file as another user of the example app, in a browser context
 * of its own: a co-author of the first editor. Close the context when done.
 */
export async function openCoAuthorEditor(
  browser: Browser,
  fileName: string,
  urlExt: RegExp,
  userId: string,
) {
  const context = await browser.newContext({
    baseURL: process.env.E2E_BASE_URL ?? DEFAULT_BASE_URL,
  });
  const editor = await openStoredEditor(await context.newPage(), fileName, urlExt, userId);
  return { context, ...editor };
}

/**
 * Create a new file of the requested type and return the name the example app
 * generated for it (e.g. `new (3).docx`), leaving no editor tab open.
 *
 * The app names new files itself and redirects the editor tab to
 * `?fileName=<generated name>`, so reading it back off the URL is the only way
 * a test can know which file is its own: the store is server-side and shared by
 * every test (it is keyed by client IP), and spec files run in parallel
 * workers. Tests must therefore scope their assertions to the names they
 * created here and never to the state of the list as a whole.
 */
export async function createStoredFile(
  page: Page,
  selector: string,
  urlExt: RegExp,
): Promise<string> {
  const { editorPage } = await openNewEditor(page, selector, urlExt);
  // searchParams already percent-decodes; do not decode a second time.
  const fileName = new URL(editorPage.url()).searchParams.get('fileName');
  if (!fileName) {
    throw new Error(`Editor URL carries no fileName parameter: ${editorPage.url()}`);
  }
  await editorPage.close();
  return fileName;
}

/**
 * Selector for a "Create new" link on the example page, by file extension.
 * Matched on href rather than on the link text or its styling class: the href
 * is what decides which file type gets created, so neither a reworded title
 * nor a restyled theme can move it.
 */
export const newFileLink = (ext: string) => `a[href*="fileExt=${ext}"]`;

/**
 * A short readable name for a test's own document, e.g. `final-save-early-1a2b3c4d.docx`.
 * The random suffix keeps parallel workers and repeated runs on a long-lived
 * server from sharing a name, while the file list stays easy to read. Use
 * uniqueFileName when the name does not need to be read.
 */
export const shortFileName = (label: string, ext: string) =>
  `${label}-${randomUUID().slice(0, 8)}.${ext}`;

/** A name no parallel worker can be handed. See uploadStoredFile. */
export const uniqueFileName = (label: string, ext: string) => `e2e-${label}-${randomUUID()}.${ext}`;

// Documents the server ships with, used as upload payloads below so the helper
// does not depend on fixture files in this repo. Keys are the extensions the
// example app can create.
const SAMPLE_MIME: Record<string, string> = {
  docx: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  xlsx: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  pptx: 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  pdf: 'application/pdf',
};

/**
 * Upload a copy of the server's own sample document under a name of the
 * caller's choosing, and return the name it was stored as.
 *
 * Any test that deletes a file needs this rather than createStoredFile. The
 * create-new route names files itself and always hands out the lowest free
 * index, so deleting `new (3).docx` releases that name back to the pool — a
 * spec in a parallel worker can then recreate it in the window between the
 * delete and the assertion that it is gone, and the assertion fails on a file
 * that is not the one it deleted. A name we chose ourselves is never handed to
 * anybody else.
 *
 * The upload goes over page.request rather than the `#fileupload` input on
 * purpose: this is fixture setup for the deletion tests, and driving the upload
 * UI would make them fail for reasons that have nothing to do with deleting.
 */
export async function uploadStoredFile(
  page: Page,
  fileName: string,
  content?: Buffer,
): Promise<string> {
  const ext = fileName.split('.').pop() ?? '';
  const mimeType = SAMPLE_MIME[ext];
  if (!mimeType) {
    throw new Error(
      `No sample document for ".${ext}" — expected one of ${Object.keys(SAMPLE_MIME)}`,
    );
  }

  // `content` replaces the sample, for a test that needs a file of its own.
  if (content) return postUpload(page, fileName, mimeType, content);

  const samplePath = `/example/assets/document-templates/sample/sample.${ext}`;
  const sample = await page.request.get(samplePath);
  expect(sample.ok(), `could not read the sample document at ${samplePath}`).toBe(true);

  return postUpload(page, fileName, mimeType, await sample.body());
}

/**
 * The whole of the text each `frontend/fixtures/` document holds, so a test can
 * compare the editor against it exactly rather than by substring.
 *
 * Kept in step with FIXTURE_TEXT in `frontend/fixtures/make-fixtures.py`, which
 * writes those files. Change a string here and you must rebuild them —
 * uploadFixtureFile fails the test if you did not.
 */
export const FIXTURE_TEXT = {
  docx: 'Euro-Office e2e fixture paragraph',
  xlsx: 'Euro-Office e2e fixture cell',
  pptx: 'Euro-Office e2e fixture title',
  pdf: 'Euro-Office e2e fixture page',
} as const;

export type FixtureExt = keyof typeof FIXTURE_TEXT;

/**
 * Upload one of this repo's fixture documents under a name of the caller's
 * choosing, and return the name it was stored as.
 *
 * uploadStoredFile copies a sample the server already ships; this sends a file
 * whose entire content we know, which is what lets the open-* specs assert the
 * editor shows the fixture rather than merely that something opened.
 *
 * The fixture is checked against FIXTURE_TEXT before it goes up. FIXTURE_TEXT
 * exists twice — here and in make-fixtures.py — so without this a stale or
 * rebuilt-from-edited-strings fixture would surface as a content mismatch in
 * the editor, which reads as an editor bug rather than a fixture one. The
 * packages are written uncompressed, so a plain byte search is enough.
 */
export async function uploadFixtureFile(
  page: Page,
  ext: FixtureExt,
  fileName: string,
): Promise<string> {
  const buffer = await readFile(join(__dirname, '..', 'fixtures', `fixture.${ext}`));
  expect(
    buffer.includes(FIXTURE_TEXT[ext]),
    `fixture.${ext} does not contain "${FIXTURE_TEXT[ext]}" — FIXTURE_TEXT here and ` +
      'in fixtures/make-fixtures.py have drifted, or the fixture needs rebuilding: ' +
      'python3 -I frontend/fixtures/make-fixtures.py',
  ).toBe(true);
  return postUpload(page, fileName, SAMPLE_MIME[ext], buffer);
}

/** POST a file to the upload endpoint. Returns the name the app stored it
 * under, which is what the file list is keyed by and need not be the one asked
 * for. */
async function postUpload(
  page: Page,
  fileName: string,
  mimeType: string,
  buffer: Buffer,
): Promise<string> {
  const response = await page.request.post('/example/upload', {
    multipart: {
      uploadedFile: { name: fileName, mimeType, buffer },
    },
  });
  expect(response.ok(), `upload of ${fileName} failed`).toBe(true);

  const { filename } = (await response.json()) as { filename: string };
  return filename;
}

// The file list carries the percent-encoded name in `data` and `href`
// (`new (3).docx` renders as `data="new%20(3).docx"`), so every selector below
// has to encode before matching.
const storedFileLinkSelector = (fileName: string) =>
  `a.stored-edit[href="editor?fileName=${encodeURIComponent(fileName)}"]`;

const deleteButtonSelector = (fileName: string) =>
  `a.delete-file[data="${encodeURIComponent(fileName)}"]`;

/** The "Your documents" row for a given file. Empty locator once it is gone. */
export const storedFileRow = (page: Page, fileName: string) =>
  page.locator(`tr.tableRow:has(${deleteButtonSelector(fileName)})`);

/** The bin icon in that row. */
export const storedFileDeleteButton = (page: Page, fileName: string) =>
  page.locator(deleteButtonSelector(fileName));

/**
 * Remove a stored file. Hits the same endpoint the bin icon does, rather than
 * driving the UI, so it is usable for cleanup with no page on screen.
 *
 * Best effort on purpose: a cleanup failure must not fail an otherwise green
 * test, and the file may already be gone (a delete spec removed it, or the
 * server is being torn down). Returns whether the file was removed.
 */
export async function deleteStoredFile(
  request: APIRequestContext,
  fileName: string,
): Promise<boolean> {
  try {
    const response = await request.delete(`/example/file?filename=${encodeURIComponent(fileName)}`);
    return response.ok();
  } catch {
    return false;
  }
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// How long a stored file has to stop changing before cleanup will delete it,
// and how long to wait for that. See waitForStoredFileToSettle.
const SETTLE_STABLE_MS = 3_000;
const SETTLE_TIMEOUT_MS = 20_000;
const SETTLE_POLL_MS = 500;

/**
 * Wait until a stored file stops changing, i.e. until docservice has finished
 * writing back the editor tab this spec just closed.
 *
 * Deleting a file releases its name, and the create-new route hands the lowest
 * free name straight to whoever asks next — a spec in a parallel worker. If our
 * write-back is still in flight when that happens, it lands on *their* file and
 * fails their test on content it never typed. Waiting for quiet first keeps the
 * write and the delete in that order.
 *
 * Stability is a mitigation, not a proof: a write-back that has not started yet
 * reads as quiet. The window is sized well past the few seconds docservice
 * takes after the last disconnect, and cleanup only runs once a whole spec is
 * done, so in practice the write has long since begun. Treats "not listed" and
 * "download refused" as quiet — there is nothing left to wait for either way.
 */
async function waitForStoredFileToSettle(
  request: APIRequestContext,
  fileName: string,
): Promise<void> {
  const hash = async () => {
    try {
      return sha256(await storedFileBytes(request, fileName));
    } catch {
      return null;
    }
  };

  const deadline = Date.now() + SETTLE_TIMEOUT_MS;
  let previous = await hash();
  let quietSince = Date.now();

  while (Date.now() < deadline) {
    await sleep(SETTLE_POLL_MS);
    const current = await hash();
    if (current !== previous) {
      previous = current;
      quietSince = Date.now();
    } else if (Date.now() - quietSince >= SETTLE_STABLE_MS) {
      return;
    }
  }
}

/**
 * Remove the files a spec created, and empty the list. Call from afterAll:
 *
 *     test.afterAll(({ browser }) => cleanUpStoredFiles(browser, createdFiles));
 *
 * afterAll rather than afterEach, which looks like the obvious home for this.
 * The create-new route always hands out the lowest free name, so deleting
 * `new (3).docx` puts that name straight back in the pool. Delete between two
 * tests of the same spec and the second is handed the name the first just
 * released — while docservice is still writing the first one back a few
 * seconds after its tab closed. That write then lands on the second test's
 * file and the test fails on content it never typed. Waiting until the whole
 * spec is done leaves no sibling to hand the name to; waiting for the file to
 * settle first keeps the same from happening to a parallel worker.
 *
 * Needs its own context because test fixtures (`page`, `request`) are not
 * available in afterAll; it takes the same baseURL playwright.config.ts does.
 */
export async function cleanUpStoredFiles(browser: Browser, fileNames: string[]): Promise<void> {
  const names = fileNames.splice(0);
  if (names.length === 0) return;

  const context = await browser.newContext({
    baseURL: process.env.E2E_BASE_URL ?? DEFAULT_BASE_URL,
  });
  try {
    await Promise.all(
      names.map(async (name) => {
        await waitForStoredFileToSettle(context.request, name);
        await deleteStoredFile(context.request, name);
      }),
    );
  } finally {
    await context.close();
  }
}

/**
 * Evaluate a function against the editor's automation API (window.Asc.editor)
 * inside the editor iframe. The function is serialized, so it must be
 * self-contained (no closures over test scope): give a value of the test to it
 * as `arg`.
 */
export async function editorApi<T, A = undefined>(
  editorPage: Page,
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  fn: (api: any, arg: A) => T,
  arg?: A,
): Promise<T> {
  const handle = await editorPage.locator(EDITOR_IFRAME).elementHandle();
  if (!handle) throw new Error('editor iframe not found');
  const frame = await handle.contentFrame();
  if (!frame) throw new Error('editor iframe has no content frame');

  return frame.evaluate(
    ({ body, arg }) => {
      const w = window as unknown as { Asc?: { editor?: unknown } };
      const api = w.Asc?.editor;
      if (!api) throw new Error('window.Asc.editor not available');
      return new Function('api', 'arg', `return (${body})(api, arg);`)(api, arg);
    },
    { body: fn.toString(), arg },
  );
}

export const sha256 = (bytes: Buffer) => createHash('sha256').update(bytes).digest('hex');

/**
 * Download the file an editor URL points at straight from the example app's
 * storage. The file list on /example/ links every stored file with a signed
 * /example/download URL, so this works with or without JWT.
 *
 * Storage is the only reliable proof a save worked. Ctrl+S and editorPage.reload()
 * are not: the editor reports "saved" on its own, and a reload reconnects to the
 * same document key, so it is restored from docservice's cache even when the
 * file was never written back.
 */
export async function downloadStoredFile(page: Page, editorUrl: string): Promise<Buffer> {
  const fileName = new URL(editorUrl).searchParams.get('fileName');
  if (!fileName) throw new Error(`no fileName in editor URL: ${editorUrl}`);
  return storedFileBytes(page.request, fileName);
}

/** The bytes of a stored file, by name. Takes a request context so cleanup can
 * use it with no page open. */
async function storedFileBytes(request: APIRequestContext, fileName: string): Promise<Buffer> {
  const listRes = await request.get('/example/');
  const list = await listRes.text();
  const encoded = encodeURIComponent(fileName).replace(/[()]/g, (c) => `\\${c}`);
  const href = new RegExp(`href="([^"]*download\\?fileName=${encoded}[^"]*)"`).exec(list)?.[1];
  if (!href) throw new Error(`"${fileName}" is not in the example app file list`);

  // Links are absolute with a token under JWT, relative to /example/ without.
  const res = await request.get(new URL(href.replace(/&amp;/g, '&'), listRes.url()).href);
  if (!res.ok()) throw new Error(`download of "${fileName}" failed: HTTP ${res.status()}`);
  return res.body();
}

/**
 * Close the editor so docservice writes the document back to storage, wait
 * until the stored file differs from `before` (the blank template, taken right
 * after the editor opened), then open the saved file in a fresh editor tab.
 *
 * docservice only writes back a few seconds after the last editor disconnects;
 * Ctrl+S alone does not reach storage. The new tab has a new document key, so
 * what it shows was loaded from storage, not from cache.
 */
export async function saveAndReopen(page: Page, editorPage: Page, before: Buffer) {
  const editorUrl = editorPage.url();
  await editorPage.close();
  await waitForStoredFileChange(page, editorUrl, before);
  return reopenEditor(page, editorUrl);
}

/**
 * Press Ctrl+S and wait until the editor has handed its changes to the server.
 *
 * The editor's own unsaved-changes flag is read first because it is set as soon
 * as the edit is made. The "*" in the example page's title follows a moment
 * later, so waiting only for it to be absent can pass before it ever appeared,
 * and a tab closed then loses the edit.
 */
export async function saveAndWaitForServer(editorPage: Page) {
  await editorPage.keyboard.press('Control+s');
  await expect
    .poll(() => editorApi(editorPage, (api) => api.asc_isDocumentCanSave()).catch(() => true), {
      message: 'editor still holds changes the server has not accepted',
      timeout: DOCUMENT_SAVED,
    })
    .toBe(false);
  await expect(editorPage).not.toHaveTitle(/^\*/, { timeout: DOCUMENT_SAVED });
}

/** Wait until the file an editor URL points at differs from `before` in storage. */
export async function waitForStoredFileChange(page: Page, editorUrl: string, before: Buffer) {
  await expect
    .poll(async () => sha256(await downloadStoredFile(page, editorUrl)), {
      message: 'saved file in storage differs from the blank template',
      timeout: STORED_FILE_SAVED,
    })
    .not.toBe(sha256(before));
}

/**
 * Check that the file an editor URL points at stays equal to `before` in storage
 * for the whole `duration`. A negative check cannot return early, so it has to
 * watch for as long as a wrongly started save would take.
 */
export async function expectStoredFileUnchanged(
  page: Page,
  editorUrl: string,
  before: Buffer,
  duration: number,
) {
  const deadline = Date.now() + duration;
  let changed = false;
  await expect
    .poll(
      async () => {
        changed ||= sha256(await downloadStoredFile(page, editorUrl)) !== sha256(before);
        return changed || Date.now() >= deadline;
      },
      { intervals: [STORED_FILE_POLL_INTERVAL], timeout: duration + STORED_FILE_SAVED },
    )
    .toBe(true);
  expect(changed, 'stored file changed while another editor was still connected').toBe(false);
}

/** Open an editor URL in a new tab of the same context and wait until it has loaded. */
export async function reopenEditor(page: Page, editorUrl: string) {
  const reopened = await page.context().newPage();
  await reopened.goto(editorUrl);
  await expect(reopened.locator(EDITOR_IFRAME)).toBeAttached({ timeout: EDITOR_IFRAME_ATTACH });
  const frame = reopened.frameLocator(EDITOR_IFRAME);
  await expect(frame.locator('#loading-mask')).toBeHidden({ timeout: EDITOR_LOAD });
  return { editorPage: reopened, frame };
}

/** The undo toolbar button, present in every desktop editor. */
export const undoButton = (frame: ReturnType<Page['frameLocator']>) =>
  frame.locator('#slot-btn-undo button').first();

/**
 * Open the users menu in the editor header, unless it is open, and return the
 * entry of the user with exactly this name.
 */
export async function openUsersMenu(frame: ReturnType<Page['frameLocator']>, userName: string) {
  const menu = frame.locator('.cousers-menu');
  if (!(await menu.isVisible())) {
    await frame.locator('#tlb-box-users .btn-users').click();
    await expect(menu).toBeVisible();
  }
  // The first label of an entry is the name. The entry also holds the initials,
  // and a second label with the count of connections of the user.
  const name = new RegExp(`^${userName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`);
  return frame
    .locator('.cousers-list li')
    .filter({ has: frame.locator('.user-name > label:first-of-type', { hasText: name }) });
}

/** Open the users menu in the editor header and click a co-author by name. */
export async function clickUserInUsersMenu(
  frame: ReturnType<Page['frameLocator']>,
  userName: string,
) {
  await (await openUsersMenu(frame, userName)).click();
}

/**
 * A PDF of `pageCount` pages with one line of text each. The sample PDF of the
 * server is a form, which opens in the document editor. A PDF without form
 * fields opens in the PDF editor.
 */
export function makePlainPdf(pageCount: number): Buffer {
  const kids = Array.from({ length: pageCount }, (_, i) => `${4 + 2 * i} 0 R`).join(' ');
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    `<< /Type /Pages /Count ${pageCount} /Kids [${kids}] >>`,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (let i = 0; i < pageCount; i++) {
    const text = `BT /F1 24 Tf 72 720 Td (Page ${i + 1}) Tj ET`;
    objects.push(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] ' +
        `/Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + 2 * i} 0 R >>`,
    );
    objects.push(`<< /Length ${text.length} >>\nstream\n${text}\nendstream`);
  }
  let pdf = '%PDF-1.4\n';
  const offsets: number[] = [];
  objects.forEach((body, i) => {
    offsets.push(pdf.length);
    pdf += `${i + 1} 0 obj\n${body}\nendobj\n`;
  });
  const xref = pdf.length;
  pdf += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  pdf += offsets.map((offset) => `${String(offset).padStart(10, '0')} 00000 n \n`).join('');
  pdf += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xref}\n%%EOF\n`;
  return Buffer.from(pdf, 'latin1');
}

// Reads of sdkjs internals. The editor API has no public getter for these
// values. Each read is here, with the sdkjs file that defines it, so that a
// rename in sdkjs is a change of one line.

/** The cells that the active sheet of a spreadsheet shows (sdkjs cell/view/WorksheetView.js, `visibleRange`). */
export const visibleCells = (editorPage: Page) =>
  editorApi<{ c1: number; c2: number; r1: number; r2: number }>(editorPage, (api) => {
    const range = api.wb.getWorksheet().visibleRange;
    return { c1: range.c1, c2: range.c2, r1: range.r1, r2: range.r2 };
  });

/**
 * The count of co-authors whose cursor the editor knows
 * (sdkjs common/CollaborativeEditingBase.js, `m_aForeignCursors`).
 */
export const foreignCursorCount = (editorPage: Page) =>
  editorApi<number>(editorPage, () => {
    const w = window as unknown as {
      AscCommon: { CollaborativeEditing: { m_aForeignCursors: Record<string, unknown> } };
    };
    return Object.keys(w.AscCommon.CollaborativeEditing.m_aForeignCursors).length;
  });

/** The count of annotations on a page of the PDF editor (sdkjs pdf/src/document.js, `GetPageInfo`). */
export const pdfAnnotCount = (editorPage: Page, page: number) =>
  editorApi<number, number>(
    editorPage,
    (api, page) => api.getPDFDoc().GetPageInfo(page).annots.length,
    page,
  );

/**
 * Read the whole text of the open document: Select All, ask the automation API
 * for the selection, then collapse it again so the caller keeps a usable caret.
 *
 * asc_GetSelectedText() includes the trailing paragraph mark, so the result is
 * trimmed — an empty document reads back as `''` rather than `'\r\n'`.
 */
export async function readDocumentText(editorPage: Page): Promise<string> {
  await editorPage.keyboard.press('Control+A');
  const text = await editorApi<string>(editorPage, (api) => api.asc_GetSelectedText());
  await editorPage.keyboard.press('ArrowRight');
  return text.trim();
}

/**
 * The cell the grid currently has selected, as the editor reports it.
 * Returns an "error: ..." string instead of throwing while the iframe is still
 * settling, so expect.poll retries rather than failing on the first read.
 */
export const selectedCellText = (editorPage: Page) =>
  editorApi(editorPage, (api) => {
    const info = api.asc_getCellInfo();
    return info && info.asc_getText ? info.asc_getText() : null;
  }).catch((e: Error) => `error: ${e.message}`);

/**
 * Move the spreadsheet selection using the name box. It has an id, so it is the
 * stable handle — but it also takes keyboard focus, which is why every caller
 * that types or undoes afterwards presses Ctrl+Home first to get back to the
 * grid.
 */
export const selectCell = async (frame: FrameLocator, cell: string) => {
  const nameBox = frame.locator('#ce-cell-name');
  await nameBox.fill(cell);
  await nameBox.press('Enter');
};

/**
 * Select the nth shape on the current slide. Tab walks the selection through
 * the shapes; on a Title slide shape 1 is the title placeholder and shape 2 the
 * subtitle.
 */
export async function focusShape(editorPage: Page, shapeNumber: number) {
  // Escape twice: leave text editing, then deselect, so Tab starts from the
  // first shape whatever state the previous step left behind.
  await editorPage.keyboard.press('Escape');
  await editorPage.keyboard.press('Escape');
  for (let i = 0; i < shapeNumber; i++) {
    await editorPage.keyboard.press('Tab');
  }
}

/**
 * Put the caret in a shape and select all of its text. Key presses, so it
 * changes editor state: call it once, never from inside expect.poll.
 */
export async function selectShapeText(editorPage: Page, shapeNumber: number) {
  await focusShape(editorPage, shapeNumber);
  await editorPage.keyboard.press('Enter');
  await editorPage.keyboard.press('Control+A');
}

/**
 * The current selection, as the editor reports it. Read-only, so this is the
 * half that is safe to poll. Returns an "error: ..." string rather than
 * throwing while the iframe is still settling, so a poll retries.
 * Ctrl+A also selects the paragraph end, so the editor appends a line break.
 */
export const selectedText = (editorPage: Page) =>
  editorApi(editorPage, (api) => api.asc_GetSelectedText())
    .then((text) => String(text).trim())
    .catch((e: Error) => `error: ${e.message}`);

/** One-shot read of a shape's text: select, then read. */
export async function readShape(editorPage: Page, shapeNumber: number) {
  await selectShapeText(editorPage, shapeNumber);
  return selectedText(editorPage);
}

/**
 * The text of the PDF page on screen: drag the pointer across the canvas to
 * select everything on it, then read the selection back.
 *
 * A drag because the PDF editor has no working Select All — Ctrl+A, the
 * toolbar's Select all and asc_EditSelectAll each leave the selection empty on
 * a page it is displaying. Only what is on screen is selected, so this reads a
 * single page.
 */
export async function readPdfPageText(editorPage: Page, frame: FrameLocator): Promise<string> {
  const box = await frame.locator('#editor_sdk').boundingBox();
  if (!box) throw new Error('the PDF canvas is not on screen');

  // Inset so the drag starts and ends on the canvas rather than its border.
  const inset = 5;
  await editorPage.mouse.move(box.x + inset, box.y + inset);
  await editorPage.mouse.down();
  await editorPage.mouse.move(box.x + box.width - inset, box.y + box.height - inset, { steps: 20 });
  await editorPage.mouse.up();

  return selectedText(editorPage);
}
