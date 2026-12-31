/*
 * SPDX-FileCopyrightText: Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

import type { FrameLocator } from '@playwright/test';
import { test, expect } from './own-file';
import {
  EDITOR_TYPES,
  editorApi,
  editorFor,
  editorFrameEvaluateFn,
  expectUndoDisabled,
  fileMenuShortcut,
  focusShape,
  hyperlinkShortcut,
  isMacUserAgent,
  openRibbonTab,
  openSearchBar,
  typeAndCommitEdit,
} from './helpers';
import { editorViewOffset, openChartEditor } from './document/document.helpers';
import {
  clearSelection,
  expectSlideshowRunning,
  startSlideshow,
} from './presentation/presentation.helpers';

// Zen mode hides the editor chrome (toolbar, statusbar, left/right menus,
// title header) and shows an overlay with an exit button. Esc exits as well —
// unless a dialog, a window, or the editor itself used the key first
// (deselecting a shape, cancelling a cell edit, ...).

/** Matches the `zen-mode` class on the editor iframe's body among its other classes. */
const ZEN_BODY_CLASS_RE = /(^|\s)zen-mode(\s|$)/;
const ZEN_OVERLAY_CLASS = 'zen-mode-overlay';

/** Selector of the exit button in the zen mode overlay. */
const ZEN_EXIT_BUTTON = '#zen-mode-exit-btn';

/**
 * Assert that zen mode is active: the chrome is hidden and the exit overlay
 * with its button is shown. Web-first assertions retry until the state
 * settles, so a read right after a key press or click cannot see the previous
 * state.
 */
async function expectZenModeOn(frame: FrameLocator): Promise<void> {
  await expect(frame.locator('body')).toHaveClass(ZEN_BODY_CLASS_RE);
  await expect(frame.locator('.' + ZEN_OVERLAY_CLASS)).toBeVisible();
  await expect(frame.locator(ZEN_EXIT_BUTTON)).toBeVisible();

  // All chrome is gone — toolbar, statusbar, left and right menus, title
  // header. Asserting the shared hideable marker rather than individual ids
  // keeps the check stable across editor layouts.
  const hideables = frame.locator('.zen-mode-hideable');
  expect(await hideables.count()).toBeGreaterThan(0);
  await expect(frame.locator('.zen-mode-hideable:visible')).toHaveCount(0);
}

/**
 * Assert that zen mode is off: the `zen-mode` class is gone from the editor
 * body and the exit overlay with its button is hidden. Retries while an
 * exit is still in flight.
 */
async function expectZenModeOff(frame: FrameLocator): Promise<void> {
  await expect(frame.locator('body')).not.toHaveClass(ZEN_BODY_CLASS_RE);
  await expect(frame.locator('.' + ZEN_OVERLAY_CLASS)).toBeHidden();
  await expect(frame.locator(ZEN_EXIT_BUTTON)).toBeHidden();
  await expect(frame.locator('#toolbar')).toBeVisible();
  await expect(frame.locator('#statusbar')).toBeVisible();
}

/** Click the zen mode overlay's exit button. */
async function clickZenModeExitButton(frame: FrameLocator) {
  await frame.locator(ZEN_EXIT_BUTTON).click();
}

/** Open the View tab and click the Zen Mode button. */
async function enterZenMode(frame: FrameLocator) {
  await openRibbonTab(frame, 'view');

  await frame.locator('#slot-btn-zenmode button').click();

  await expectZenModeOn(frame);
}

/** The zen mode toggle shortcut on macOS and on other platforms. */
function zenModeShortcut(isMac: boolean) {
  return isMac ? 'Meta+Shift+z' : 'Control+Shift+z';
}

// File handling is the ownFile fixture's job: every test opens its own
// upload, named after the test title and deleted when the test ends, pass or
// fail. None of these tests exercises the create-new route itself.
//
// Tags live on the describes, one describe per editor, in the README's order
// (area first, then @regression), so combined greps like
// `--grep "@document.*@regression"` match.

// One test per editor walks every way in and out: the View tab button and
// Esc, then the Ctrl+Shift+Z (Cmd+Shift+Z on macOS) toggle shortcut, which
// enters zen mode without opening the View tab and leaves it again. The
// shortcut works in every editor type, so this must hold for all of them.
// No transition may register an undoable edit: the undo button stays
// disabled throughout.
for (const editor of EDITOR_TYPES) {
  test.describe(`Zen mode - ${editor.label} editor`, { tag: [editor.tag, '@regression'] }, () => {
    test('entering and leaving zen mode', async ({ ownFile }) => {
      const { editorPage, frame } = await ownFile.open(editor.fileExt);

      // A new presentation opens with the title placeholder selected; the
      // first Esc would be consumed by deselecting it instead of exiting zen
      // mode. Clear any default selection so the test exercises the plain
      // enter/exit path. No-op outside the presentation editor, hence the
      // unconditional call for every editor type.
      await clearSelection(editorPage);

      await test.step('enter zen mode from the View tab', async () => {
        await expectUndoDisabled(frame);
        await enterZenMode(frame);
        await expectUndoDisabled(frame);
      });

      await test.step('Esc exits zen mode and restores the chrome', async () => {
        // The overlay visibility is asserted by the expectZenModeOff check.
        await editorPage.keyboard.press('Escape');
        await expectZenModeOff(frame);
        await expectUndoDisabled(frame);
      });

      // Focus the editor surface so the shortcut does not depend on where
      // focus happens to land.
      await frame.locator('#editor_sdk').click();

      const isMac = await isMacUserAgent(editorPage);
      const shortcut = zenModeShortcut(isMac);

      await test.step('the toggle shortcut enters zen mode', async () => {
        await editorPage.keyboard.press(shortcut);
        await expectZenModeOn(frame);
        await expectUndoDisabled(frame);
      });

      await test.step('the toggle shortcut leaves zen mode again', async () => {
        await editorPage.keyboard.press(shortcut);
        await expectZenModeOff(frame);
        await expectUndoDisabled(frame);
      });
    });
  });
}

// ---------------------------------------------------------------------------
// Focus handling, Esc in non-modal windows, the File-menu exit path,
// editor-consumed Esc, and localization of the ruler space.
// ---------------------------------------------------------------------------

for (const editor of EDITOR_TYPES) {
  test.describe(
    `Zen mode keyboard flows - ${editor.label} editor`,
    { tag: [editor.tag, '@regression'] },
    () => {
      if (editor.label !== 'Presentation') {
        // Typing only registers an undoable edit in Document and Spreadsheet; a
        // fresh Presentation slide has no focused text box, so this test skips it.
        // One test covers the whole focus story around zen mode: typing right after
        // entering (the View tab button must hand focus back to the document),
        // clicking and typing while the overlay is up, and typing again after
        // leaving via the overlay button (the focus the button holds must not die
        // with it).
        test('typing reaches the document before, during, and after zen mode', async ({
          ownFile,
        }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          await test.step('enter zen mode on a clean document', async () => {
            await expectUndoDisabled(frame);
            await enterZenMode(frame);
          });

          await test.step('typing reaches the document right after entering', async () => {
            await typeAndCommitEdit(editorPage, frame, 'focus');
          });

          await test.step('the document stays reachable behind the overlay', async () => {
            await frame.locator('#editor_sdk').click();
            await typeAndCommitEdit(editorPage, frame, 'zen');
          });

          await test.step('the overlay button exits zen mode', async () => {
            await clickZenModeExitButton(frame);
            await expectZenModeOff(frame);
          });

          await test.step('typing still reaches the document after leaving', async () => {
            await typeAndCommitEdit(editorPage, frame, 'focus');
          });
        });

        // The Ctrl+F search bar opens without leaving zen mode, and Esc closes it
        // without also leaving zen mode. In its field, Ctrl+Shift+Z is the browser's
        // native redo: the shortcut redoes the field's own edit and does not toggle
        // zen mode. Presentation is skipped like the neighbouring keyboard-input
        // tests.
        test('zen mode and the Ctrl+F search bar', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          const isMac = await isMacUserAgent(editorPage);
          const searchInput = frame.locator('#search-bar-text');

          await test.step('enter zen mode', async () => {
            await enterZenMode(frame);
          });

          const searchBar =
            await test.step('the search bar opens without leaving zen mode', async () => {
              const bar = await openSearchBar(editorPage, frame);
              await expectZenModeOn(frame);
              return bar;
            });

          await test.step('Esc closes the search bar but stays in zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expect(searchBar).toBeHidden();
            // Zen mode survives closing the window.
            await expectZenModeOn(frame);
          });

          await test.step('a plain Esc afterwards exits zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOff(frame);
          });

          await test.step('the search bar reopens with zen mode off', async () => {
            await openSearchBar(editorPage, frame);
            await expect(searchInput).toBeVisible();
          });

          await test.step('build one native undo step in the field', async () => {
            // Type, then delete a char.
            await searchInput.click();
            await editorPage.keyboard.type('abc');
            await expect(searchInput).toHaveValue('abc');
            await editorPage.keyboard.press('Backspace');
            await expect(searchInput).toHaveValue('ab');
          });

          await test.step('native undo restores the char', async () => {
            // The precondition for testing redo.
            await editorPage.keyboard.press(isMac ? 'Meta+z' : 'Control+z');
            await expect(searchInput).toHaveValue('abc');
          });

          await test.step('the zen shortcut redoes natively and never toggles zen mode', async () => {
            // The deletion is redone, so the char is gone again...
            await editorPage.keyboard.press(zenModeShortcut(isMac));
            await expect(searchInput).toHaveValue('ab');

            // ...and zen mode never turned on; the panel being typed in stays.
            await expectZenModeOff(frame);
            await expect(searchBar).toBeVisible();
          });
        });
      }

      // Requesting the File menu from zen mode must leave zen mode so the menu
      // stays visible and keyboard input keeps working; with the menu open, the
      // toggle shortcut is ignored — zen mode stays off and the menu stays open.
      // The File menu is available in every editor type, so this must hold for
      // all of them.
      test('zen mode and the File menu', async ({ ownFile }) => {
        const { editorPage, frame } = await ownFile.open(editor.fileExt);

        // The File menu shortcut is ctrl+alt+f on macOS and alt+f elsewhere.
        const isMac = await isMacUserAgent(editorPage);
        const fileMenu = frame.locator('#file-menu-panel');

        await test.step('enter zen mode', async () => {
          await enterZenMode(frame);
        });

        await test.step('the File menu shortcut exits zen mode and opens the menu', async () => {
          await editorPage.keyboard.press(fileMenuShortcut(isMac));

          await expect(fileMenu).toBeVisible();
          await expectZenModeOff(frame);
        });

        await test.step('the toggle shortcut is ignored while the menu is open', async () => {
          await editorPage.keyboard.press(zenModeShortcut(isMac));

          // Zen mode stays off and the menu stays open.
          await expectZenModeOff(frame);
          await expect(fileMenu).toBeVisible();
        });

        await test.step('Esc closes the File menu', async () => {
          await editorPage.keyboard.press('Escape');
          await expect(fileMenu).toBeHidden();
        });
      });

      // An open modal dialog wins over Esc: Esc closes the dialog and zen mode
      // stays on until a plain Esc with nothing else open. The dialog is a real
      // one the editor opens itself (Ctrl+K opens the hyperlink dialog), not a
      // window built by the test.
      test('Esc closes an open modal dialog and stays in zen mode', async ({ ownFile }) => {
        const { editorPage, frame } = await ownFile.open(editor.fileExt);

        // A shape must be selected first: the presentation editor offers the
        // hyperlink dialog only for a selection.
        // eslint-disable-next-line playwright/no-conditional-in-test
        if (editor.label === 'Presentation') {
          await focusShape(editorPage, 1);
        }

        const dialog = frame.locator('.asc-window.modal:visible');
        // The number of open modal dialogs.
        const maskCounter = () =>
          editorFrameEvaluateFn(editorPage, () => {
            const mask = document.querySelector('.modals-mask');
            return mask ? parseInt(mask.getAttribute('counter') || '0', 10) : 0;
          });

        await test.step('enter zen mode', async () => {
          await enterZenMode(frame);
        });

        await test.step('Ctrl+K opens the hyperlink dialog on top of zen mode', async () => {
          const isMac = await isMacUserAgent(editorPage);
          await editorPage.keyboard.press(hyperlinkShortcut(isMac));

          await expect(dialog).toBeVisible();
          await expect.poll(maskCounter).toBe(1);
          await expectZenModeOn(frame);
        });

        await test.step('Esc closes the dialog and stays in zen mode', async () => {
          await editorPage.keyboard.press('Escape');
          await expect(dialog).toHaveCount(0);
          await expect.poll(maskCounter).toBe(0);
          await expectZenModeOn(frame);
        });

        // In the presentation editor a shape is still selected after the
        // dialog closes (the hyperlink dialog requires a selection). The next
        // Esc is consumed by deselecting that shape, so zen mode stays; only
        // the Esc after that exits. The document and spreadsheet editors have
        // no selection here, so their next Esc exits directly.
        // eslint-disable-next-line playwright/no-conditional-in-test
        if (editor.label === 'Presentation') {
          await test.step('Esc deselects the still-selected shape and stays in zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOn(frame);
          });
        }

        await test.step('a plain Esc with nothing else open exits zen mode', async () => {
          await editorPage.keyboard.press('Escape');
          await expectZenModeOff(frame);
        });
      });

      if (editor.label === 'Document') {
        // The embedded spreadsheet editors (chart / OLE / mail merge) have no View
        // tab and no Zen Mode button, so the toggle shortcut must be ignored there
        // as well. The chart editor stands in for all three.
        test('Ctrl+Shift+Z is ignored inside the embedded chart editor', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          const { chartEditor, frameEditor } =
            await test.step('open the embedded chart editor', () =>
              openChartEditor(editorPage, frame));

          await test.step('the toggle shortcut is ignored inside the embedded editor', async () => {
            // Click a cell so the key goes to the embedded editor, as when a user
            // edits the chart data. The click has to aim at the overlay canvas: the
            // grid's own #ws-canvas sits under #ws-canvas-graphic-overlay, which is
            // absolutely positioned over it and is what a user's click actually
            // lands on (sdkjs/cell/css/main.css), so clicking #ws-canvas directly
            // never becomes actionable.
            await frameEditor.locator('#ws-canvas-graphic-overlay').click();

            const isMac = await isMacUserAgent(editorPage);
            await editorPage.keyboard.press(zenModeShortcut(isMac));

            // Neither the embedded editor nor the document editor enters zen mode.
            // The overlay element is not a marker of zen mode being on: every editor
            // creates it on launch and CSS keeps it display:none until the
            // controller shows it, so the assertion is that it stays hidden.
            await expect(frameEditor.locator('body')).not.toHaveClass(ZEN_BODY_CLASS_RE);
            await expect(frameEditor.locator('.' + ZEN_OVERLAY_CLASS)).toBeHidden();
            await expect(frameEditor.locator(ZEN_EXIT_BUTTON)).toBeHidden();
            await expectZenModeOff(frame);
          });

          await test.step('the chart editor keeps working', async () => {
            await expect(chartEditor).toBeVisible();
            await expect(frameEditor.locator('#id-toolbar-rtn-edit-chart-data')).toBeVisible();
          });
        });

        // Same rule in the document editor: Esc leaves the table draw mode the
        // editor itself is in and stays in zen mode; only the next, unused Esc
        // exits. The draw mode (Insert tab > Insert Table > Draw table) is turned
        // on before entering zen mode — the ribbon is hidden while zen mode is
        // active — and must survive entering it, which the second step asserts.
        test('Esc leaves the table draw mode without leaving zen mode', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          const isDrawTablePen = () => editorApi(editorPage, (api) => Boolean(api.isDrawTablePen));

          await test.step('turn on the table draw mode', async () => {
            await openRibbonTab(frame, 'ins');
            await frame.locator('#slot-btn-instable button').click();
            await frame
              .locator('ul.dropdown-menu:visible a.menu-item', { hasText: 'Draw table' })
              .click();
            await expect.poll(() => isDrawTablePen()).toBe(true);
          });

          await test.step('enter zen mode', async () => {
            await enterZenMode(frame);
            // The draw mode survives entering zen mode, so the Esc below has
            // something to cancel.
            await expect.poll(() => isDrawTablePen()).toBe(true);
          });

          await test.step('Esc leaves the draw mode but stays in zen mode', async () => {
            // The Esc went to leaving the draw mode, so zen mode stays.
            await editorPage.keyboard.press('Escape');
            await expect.poll(() => isDrawTablePen()).toBe(false);
            await expectZenModeOn(frame);
          });

          await test.step('the next, unconsumed Esc exits zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOff(frame);
          });
        });

        // Zen mode must reclaim the space the rulers take and restore it on exit.
        // Rulers are a document layout feature — the spreadsheet has no vertical
        // ruler, so the offset preconditions only hold for the document editor.
        test('zen mode reclaims the ruler space and restores it on exit', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          // Poll until the rulers have claimed their space instead of reading once.
          await expect.poll(() => editorViewOffset(editorPage)).not.toBeNull();
          const before = await editorViewOffset(editorPage);
          expect(before).not.toBeNull();
          expect(before!.left).toBeGreaterThan(0); // rulers take space by default

          await test.step('zen mode reclaims the ruler space', async () => {
            await enterZenMode(frame);
            await expect.poll(() => editorViewOffset(editorPage)).toEqual({ left: 0, top: 0 });
          });

          await test.step('exiting zen mode restores the ruler space', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOff(frame);
            await expect.poll(() => editorViewOffset(editorPage)).toEqual(before);
          });
        });
      }

      if (editor.label === 'Presentation') {
        // A plain Esc that the editor itself uses (deselecting a shape, here in the
        // presentation editor) must not leave zen mode; only the next, unused Esc
        // does.
        test('Esc deselects a selected shape without leaving zen mode', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          const selectedCount = () =>
            editorApi(editorPage, (api) => api.asc_getSelectedDrawingObjectsCount());

          await test.step('select the title placeholder', async () => {
            await focusShape(editorPage, 1);
            await expect.poll(() => selectedCount()).toBeGreaterThan(0);
          });

          await test.step('enter zen mode', async () => {
            await enterZenMode(frame);
          });

          await test.step('Esc deselects the shape but stays in zen mode', async () => {
            // The Esc went to deselecting the shape, so zen mode stays.
            await editorPage.keyboard.press('Escape');
            await expect.poll(() => selectedCount()).toBe(0);
            await expectZenModeOn(frame);
          });

          await test.step('the next, unconsumed Esc exits zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOff(frame);
          });
        });
      }

      if (editor.label === 'Spreadsheet') {
        // Same rule in the spreadsheet: Esc cancels an in-progress cell edit and
        // stays in zen mode; only the next Esc exits.
        test('Esc cancels a cell edit without leaving zen mode', async ({ ownFile }) => {
          const { editorPage, frame } = await ownFile.open(editor.fileExt);

          const isCellEdited = () => editorApi(editorPage, (api) => Boolean(api.isCellEdited));

          await test.step('enter zen mode', async () => {
            await enterZenMode(frame);
          });

          await test.step('start a cell edit', async () => {
            await editorPage.keyboard.press('Control+Home');
            await editorPage.keyboard.type('5');
            await expect.poll(() => isCellEdited()).toBe(true);
          });

          await test.step('Esc cancels the cell edit but stays in zen mode', async () => {
            // The Esc went to cancelling the cell edit, so zen mode stays.
            await editorPage.keyboard.press('Escape');
            await expect.poll(() => isCellEdited()).toBe(false);
            await expectZenModeOn(frame);
          });

          await test.step('the next Esc exits zen mode', async () => {
            await editorPage.keyboard.press('Escape');
            await expectZenModeOff(frame);
          });
        });
      }
    },
  );
}

// ---------------------------------------------------------------------------
// Zen mode vs the presentation slideshow.
//
// While the slideshow runs it takes the keyboard: one Esc must end only the
// show and land back in zen mode, and the toggle shortcut must do nothing
// behind the overlay.
//
// Headless Chromium denies fullscreen requests, which would raise an error
// dialog that swallows the Esc, so the show runs windowed.
// ---------------------------------------------------------------------------

test.describe('Zen mode and the slideshow', { tag: ['@presentation', '@regression'] }, () => {
  // One test walks the whole interaction, each phase building on the last:
  // the toggle shortcut is ignored while the show runs (zen mode keeps its
  // state), one Esc ends only the show and lands back in zen mode, a second
  // Esc leaves zen mode, and with zen mode off the same shortcut must not
  // enter it behind the overlay either.
  test('Esc and the toggle shortcut during a slideshow', async ({ ownFile }) => {
    const editor = editorFor('Presentation');
    const { editorPage, frame } = await ownFile.open(editor.fileExt);

    const isMac = await isMacUserAgent(editorPage);

    await test.step('enter zen mode and start the slideshow', async () => {
      await enterZenMode(frame);
      await startSlideshow(editorPage, frame, isMac);
    });

    await test.step('the toggle shortcut is ignored while the show runs', async () => {
      await editorPage.keyboard.press(zenModeShortcut(isMac));

      // Zen mode keeps its state and the slideshow goes on behind the overlay.
      await expectZenModeOn(frame);
      await expectSlideshowRunning(frame);
    });

    await test.step('one Esc ends only the slideshow', async () => {
      await editorPage.keyboard.press('Escape');
      await expect(frame.locator('#pe-preview')).toBeHidden();

      // Zen mode is still on behind it.
      await expectZenModeOn(frame);
    });

    // Ending the slideshow can leave the shown shape selected (with a text
    // selection inside it); each such state would consume the next Esc
    // before zen mode can exit. Clear any selection state explicitly so the
    // test does not depend on how many layers the show left behind.
    await test.step('clear any selection state the slideshow left behind', async () => {
      await clearSelection(editorPage);
    });

    await test.step('a deliberate Esc leaves zen mode', async () => {
      await editorPage.keyboard.press('Escape');
      await expectZenModeOff(frame);
    });

    await test.step('start the slideshow again with zen mode off', async () => {
      await startSlideshow(editorPage, frame, isMac);
    });

    await test.step('the toggle shortcut does not enter zen mode behind the overlay', async () => {
      await editorPage.keyboard.press(zenModeShortcut(isMac));
      await expectZenModeOff(frame);
      await expectSlideshowRunning(frame);
    });
  });
});

// ---------------------------------------------------------------------------
// Zen mode in the PDF editor.
//
// The PDF editor has no create-new route — it opens from an uploaded file — so
// this describe uploads its own fixture through ownFile, which names it after
// the test and deletes it when the test ends. The PDF Esc branch consumes the
// key for its own tools (ink drawer, marker, add-shape, redact, link) and for
// the fallback deselect/escape-form; the redact tool is toggled through the api
// so the consumed Esc is deterministic.
// ---------------------------------------------------------------------------

test.describe('Zen mode (PDF editor)', { tag: ['@pdf', '@regression'] }, () => {
  test('Esc leaves the redact tool without leaving zen mode', async ({ ownFile }) => {
    const { editorPage, frame } = await ownFile.open('pdf', { content: 'fixture' });

    // Prove the PDF editor actually loaded; the other editors answer false.
    await expect
      .poll(() => editorApi(editorPage, (api) => api.isPdfEditor()).catch(() => false))
      .toBe(true);

    const isRedactTool = () => editorApi(editorPage, (api) => Boolean(api.IsRedactTool()));

    await test.step('enter zen mode', async () => {
      await enterZenMode(frame);
    });

    await test.step('turn on the redact tool through the api', async () => {
      await editorApi(editorPage, (api) => api.SetRedactTool(true));
      await expect.poll(() => isRedactTool()).toBe(true);
      await expectZenModeOn(frame);
    });

    await test.step('Esc leaves the redact tool but stays in zen mode', async () => {
      await editorPage.keyboard.press('Escape');
      await expect.poll(() => isRedactTool()).toBe(false);
      await expectZenModeOn(frame);
    });

    await test.step('the next, unconsumed Esc exits zen mode', async () => {
      await editorPage.keyboard.press('Escape');
      await expectZenModeOff(frame);
    });
  });
});
