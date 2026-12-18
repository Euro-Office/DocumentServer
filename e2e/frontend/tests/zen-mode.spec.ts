/*
 * SPDX-FileCopyrightText: Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

import { test, expect, FrameLocator } from '@playwright/test';
import {
  EDITOR_TYPES,
  editorApi,
  editorFor,
  editorFrameEvaluateFn,
  focusShape,
  openNewEditor,
  openRibbonTab,
  undoEnabled,
} from './helpers';
import { editorViewOffset } from './document/document.helpers';

// Zen mode: the View tab button hides all chrome (toolbar, statusbar,
// left/right menus, title header) via the body-level `zen-mode` class and the
// `.zen-mode-hideable` CSS contract, and shows an overlay with an exit button.
// Esc exits as well — unless a modal window, a non-modal window, or the
// editor itself (deselecting a shape, cancelling a cell edit, ...) consumed
// the key first.

/** While zen mode is on, the controller toggles this class on the editor iframe's body. */
const ZEN_BODY_CLASS = 'zen-mode';
const ZEN_OVERLAY_CLASS = 'zen-mode-overlay';

/** Selector of the exit button in the zen mode overlay. */
const ZEN_EXIT_BUTTON = '#zen-mode-exit-btn';

/**
 * Whether zen mode is active: the editor body carries the `zen-mode` class
 * and the exit overlay with its button is shown.
 */
async function zenModeActive(frame: FrameLocator): Promise<boolean> {
  const bodyClass = await frame.locator('body').getAttribute('class');
  const hasClass = bodyClass !== null && bodyClass.split(/\s+/).includes(ZEN_BODY_CLASS);
  const overlayVisible = await frame.locator('.' + ZEN_OVERLAY_CLASS).isVisible();
  const exitVisible = await frame.locator(ZEN_EXIT_BUTTON).isVisible();
  return hasClass && overlayVisible && exitVisible;
}

/** Click the zen mode overlay's exit button. */
async function clickZenModeExitButton(frame: FrameLocator) {
  await frame.locator(ZEN_EXIT_BUTTON).click();
}

/** Open the View tab and click the Zen Mode button. */
async function enterZenMode(frame: FrameLocator) {
  await openRibbonTab(frame, 'view');

  await frame.locator('#slot-btn-zenmode button').click();

  expect(await zenModeActive(frame)).toBe(true);
}

/**
 * The File menu shortcut: ctrl+alt+f on macOS and alt+f elsewhere (the app
 * decides from the user agent, not navigator.platform).
 */
function fileMenuShortcut(isMac: boolean) {
  return isMac ? 'Control+Alt+f' : 'Alt+f';
}

/**
 * The zen mode toggle shortcut: command+shift+z on macOS and ctrl+shift+z
 * elsewhere (the app decides from the user agent, not navigator.platform).
 */
function zenModeShortcut(isMac: boolean) {
  return isMac ? 'Meta+Shift+z' : 'Control+Shift+z';
}

test.describe('Zen mode', { tag: '@regression' }, () => {
  for (const editor of EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `hide chrome and exit via Esc (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        await enterZenMode(frame);

        // Every element marked hideable is gone — the toolbar, statusbar, left
        // and right menus, and the title header all carry the class. Checking
        // the class contract (not individual ids) keeps this stable across
        // editor layouts.
        const hideables = frame.locator('.zen-mode-hideable');
        const count = await hideables.count();
        expect(count).toBeGreaterThan(0);
        for (let i = 0; i < count; i++) {
          await expect(hideables.nth(i)).toBeHidden();
        }

        // Esc leaves zen mode and restores the chrome (the overlay visibility
        // is asserted by the zenModeActive check below).
        await editorPage.keyboard.press('Escape');
        expect(await zenModeActive(frame)).toBe(false);
        await expect(frame.locator('#toolbar')).toBeVisible();
        await expect(frame.locator('#statusbar')).toBeVisible();
      },
    );
  }
});

// ---------------------------------------------------------------------------
// Focus handling, Esc in non-modal windows, the File-menu exit path,
// editor-consumed Esc, and localization of the ruler space.
// ---------------------------------------------------------------------------

test.describe('Zen mode keyboard flows', { tag: '@regression' }, () => {
  // Typing only registers an undoable edit in Document and Spreadsheet; a
  // fresh Presentation slide has no focused text box, so every keyboard-
  // input test skips it.
  for (const editor of EDITOR_TYPES.filter((e) => e.label !== 'Presentation')) {
    // Clicking the View tab button must hand focus back to the document, so
    // typing right after entering zen mode reaches the document.
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `typing reaches the document after entering zen mode (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        expect(await undoEnabled(frame)).toBe(false);
        await enterZenMode(frame);

        await editorPage.keyboard.type('focus');
        // Enter commits the cell edit in the spreadsheet; in the document
        // editors it just adds a paragraph — either way the edit registers.
        await editorPage.keyboard.press('Enter');
        expect(await undoEnabled(frame)).toBe(true);
      },
    );

    // The overlay exit button hides itself when leaving zen mode; the focus
    // it still holds must not die with it.
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `typing reaches the document after leaving zen mode via the overlay button (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        expect(await undoEnabled(frame)).toBe(false);
        await enterZenMode(frame);

        await clickZenModeExitButton(frame);
        expect(await zenModeActive(frame)).toBe(false);

        await editorPage.keyboard.type('focus');
        // Enter commits the cell edit in the spreadsheet; in the document
        // editors it just adds a paragraph — either way the edit registers.
        await editorPage.keyboard.press('Enter');
        expect(await undoEnabled(frame)).toBe(true);
      },
    );

    // The overlay covers the viewport with pointer-events: none, so the
    // document surface stays reachable — click it, type while in zen mode,
    // then leave via the overlay's button and keep editing.
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `exit via the overlay button and keep editing (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        await enterZenMode(frame);

        await frame.locator('#editor_sdk').click();
        await editorPage.keyboard.type('zen');
        // Enter commits the cell edit in the spreadsheet; in the document
        // editors it just adds a paragraph — either way the edit registers.
        await editorPage.keyboard.press('Enter');
        expect(await undoEnabled(frame)).toBe(true);

        await clickZenModeExitButton(frame);
        expect(await zenModeActive(frame)).toBe(false);
        await expect(frame.locator('#toolbar')).toBeVisible();
        await expect(frame.locator('#statusbar')).toBeVisible();
      },
    );

    // The Ctrl+F search bar is a non-modal window (no .modals-mask counter):
    // Esc must close it without also leaving zen mode.
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `Esc closes the Ctrl+F search bar without leaving zen mode (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        await enterZenMode(frame);

        await editorPage.keyboard.press('Control+f');
        const searchBar = frame.locator('.asc-window.search-bar');
        await expect(searchBar).toBeVisible();
        // Opening the search bar must not leave zen mode either.
        expect(await zenModeActive(frame)).toBe(true);

        await editorPage.keyboard.press('Escape');
        await expect(searchBar).toBeHidden();
        // Zen mode survives closing the window; plain Esc afterwards still exits.
        expect(await zenModeActive(frame)).toBe(true);
        await editorPage.keyboard.press('Escape');
        expect(await zenModeActive(frame)).toBe(false);
      },
    );
  }

  // Ctrl+Shift+Z (Cmd+Shift+Z on macOS) toggles zen mode from the keyboard:
  // the same shortcut enters zen mode without opening the View tab and
  // leaves it again. The shortcut belongs to the shared application shell,
  // so this must hold for every editor type.
  for (const editor of EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `Ctrl+Shift+Z toggles zen mode (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        // The app decides from the user agent, not navigator.platform.
        const isMac = await editorFrameEvaluateFn(editorPage, () =>
          /macintosh|mac os x/i.test(navigator.userAgent),
        );
        const shortcut = zenModeShortcut(isMac);

        await editorPage.keyboard.press(shortcut);
        expect(await zenModeActive(frame)).toBe(true);

        await editorPage.keyboard.press(shortcut);
        expect(await zenModeActive(frame)).toBe(false);
        await expect(frame.locator('#toolbar')).toBeVisible();
        await expect(frame.locator('#statusbar')).toBeVisible();
      },
    );
  }

  // Requesting the File menu from zen mode must leave zen mode so the menu
  // stays visible and keyboard input keeps working. The File menu and its
  // shortcut belong to the shared application shell, so this must hold for
  // every editor type.
  for (const editor of EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `requesting the File menu exits zen mode (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        await enterZenMode(frame);

        // The File menu shortcut is ctrl+alt+f on macOS and alt+f elsewhere (the
        // app decides from the user agent, not navigator.platform).
        const isMac = await editorFrameEvaluateFn(editorPage, () =>
          /macintosh|mac os x/i.test(navigator.userAgent),
        );
        await editorPage.keyboard.press(fileMenuShortcut(isMac));

        await expect(frame.locator('#file-menu-panel')).toBeVisible();
        expect(await zenModeActive(frame)).toBe(false);

        await editorPage.keyboard.press('Escape');
        await expect(frame.locator('#file-menu-panel')).toBeHidden();
      },
    );
  }

  // An open modal window wins over the Esc handler: Esc closes the modal and
  // stays in zen mode until a plain Esc with nothing else open. The window
  // machinery (Common.UI.Window, .modals-mask counter) is the same in every
  // editor, so this runs for all of them.
  for (const editor of EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(
      `Esc closes an open modal window and stays in zen mode (${editor.label})`,
      { tag: editor.tag },
      async ({ page }) => {
        const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

        await enterZenMode(frame);

        // Open a modal window through the application's own window component,
        // the same machinery every modal dialog uses (.modals-mask counter).
        await editorFrameEvaluateFn(editorPage, () => {
          // eslint-disable-next-line @typescript-eslint/no-explicit-any
          const w = new (window as any).Common.UI.Window({
            id: 'zen-e2e-modal',
            modal: true,
            header: true,
            title: 'zen-e2e-modal',
            width: 320,
            height: 120,
            toolclose: 'hide',
            items: [],
          });
          w.show();
        });
        const modal = frame.locator('#zen-e2e-modal');
        await expect(modal).toBeVisible();
        expect(await zenModeActive(frame)).toBe(true);

        await editorPage.keyboard.press('Escape');
        await expect(modal).toBeHidden();
        expect(await zenModeActive(frame)).toBe(true);

        await editorPage.keyboard.press('Escape');
        expect(await zenModeActive(frame)).toBe(false);
      },
    );
  }

  // A plain Esc that the editor itself consumes (deselecting a shape, here
  // in the presentation editor) must not leave zen mode; only the next,
  // unconsumed Esc does.
  test(
    'Esc deselects a selected shape without leaving zen mode (Presentation)',
    { tag: '@presentation' },
    async ({ page }) => {
      const editor = editorFor('Presentation');
      const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

      // A fresh slide has a title placeholder: Tab selects it.
      await focusShape(editorPage, 1);
      const selectedCount = () =>
        editorApi(editorPage, (api) => api.asc_getSelectedDrawingObjectsCount());
      await expect.poll(() => selectedCount()).toBeGreaterThan(0);

      await enterZenMode(frame);

      // Esc deselects the shape — the editor consumed it, so zen mode stays.
      await editorPage.keyboard.press('Escape');
      await expect.poll(() => selectedCount()).toBe(0);
      expect(await zenModeActive(frame)).toBe(true);

      // The next, unconsumed Esc leaves zen mode.
      await editorPage.keyboard.press('Escape');
      expect(await zenModeActive(frame)).toBe(false);
    },
  );

  // Same rule in the spreadsheet: Esc cancels an in-progress cell edit and
  // stays in zen mode; only the next Esc exits.
  test(
    'Esc cancels a cell edit without leaving zen mode (Spreadsheet)',
    { tag: '@spreadsheet' },
    async ({ page }) => {
      const editor = editorFor('Spreadsheet');
      const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

      await enterZenMode(frame);

      await editorPage.keyboard.press('Control+Home');
      await editorPage.keyboard.type('5');
      const isCellEdited = () => editorApi(editorPage, (api) => Boolean(api.isCellEdited));
      await expect.poll(() => isCellEdited()).toBe(true);

      // Esc cancels the cell edit — consumed by the editor, zen mode stays.
      await editorPage.keyboard.press('Escape');
      await expect.poll(() => isCellEdited()).toBe(false);
      expect(await zenModeActive(frame)).toBe(true);

      await editorPage.keyboard.press('Escape');
      expect(await zenModeActive(frame)).toBe(false);
    },
  );

  // Rulers hidden by the CSS alone still keep their space: the viewer
  // (sdkjs) positions the main view with the ruler offsets. Zen mode must
  // reclaim the space through the api and restore the setting on exit.
  // Rulers are a document layout feature — the spreadsheet has no vertical
  // ruler, so the layout-offset preconditions only hold for the document
  // editor.
  test(
    'zen mode reclaims the ruler space and restores it on exit (Document)',
    { tag: '@document' },
    async ({ page }) => {
      const editor = editorFor('Document');
      const { editorPage, frame } = await openNewEditor(page, editor.selector, editor.fileExt);

      // The offset settles asynchronously after the sdkjs layout; poll until
      // the rulers have actually claimed their space instead of reading once.
      await expect.poll(() => editorViewOffset(editorPage)).not.toBeNull();
      const before = await editorViewOffset(editorPage);
      expect(before).not.toBeNull();
      expect(before!.left).toBeGreaterThan(0); // rulers take space by default

      await enterZenMode(frame);
      await expect.poll(() => editorViewOffset(editorPage)).toEqual({ left: 0, top: 0 });

      await editorPage.keyboard.press('Escape');
      expect(await zenModeActive(frame)).toBe(false);
      await expect.poll(() => editorViewOffset(editorPage)).toEqual(before);
    },
  );
});
