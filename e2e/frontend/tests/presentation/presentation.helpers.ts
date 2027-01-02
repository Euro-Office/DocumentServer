/*
 * SPDX-FileCopyrightText: Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

// Helpers specific to the presentation editor (the slideshow, its selection
// state). Generic editor helpers live in ../helpers.ts.
import { FrameLocator, Page, expect } from '@playwright/test';

import { editorApi, editorFrameEvaluateFn } from '../helpers';

/**
 * The slideshow shortcut: command+shift+enter on macOS and ctrl+f5 elsewhere
 * (the app decides from the user agent, not navigator.platform).
 */
export function previewShortcut(isMac: boolean) {
  return isMac ? 'Meta+Shift+Enter' : 'Control+F5';
}

/**
 * Assert that the slideshow is actually running: sdkjs appends the
 * demonstration canvas only when the show starts, so the canvas — not the
 * #pe-preview overlay, which appears earlier — is the running signal.
 */
export async function expectSlideshowRunning(frame: FrameLocator): Promise<void> {
  await expect(frame.locator('#presentation-preview canvas')).toBeVisible();
}

/**
 * Start the slideshow from the keyboard and wait until the show is actually
 * running: the #pe-preview overlay appears first, but sdkjs appends the
 * demonstration canvas — and binds its window key handler — only when the
 * show starts.
 *
 * Headless Chromium denies requestFullscreen ("not granted"); the rejected
 * promise reaches sdkjs's unhandledrejection handler, which raises an
 * "error occurred" modal that then swallows the Esc. Stub the request so the
 * show runs windowed, as in browsers without fullscreen support.
 */
export async function startSlideshow(editorPage: Page, frame: FrameLocator, isMac: boolean) {
  await editorFrameEvaluateFn(editorPage, () => {
    Element.prototype.requestFullscreen = function () {
      return Promise.resolve();
    };
  });
  await editorPage.keyboard.press(previewShortcut(isMac));
  await expect(frame.locator('#pe-preview')).toBeVisible();
  await expectSlideshowRunning(frame);
}

/**
 * Drop the presentation's selection: every selected shape, and the group, text,
 * chart, crop and geometry selection inside them.
 *
 * A presentation can hold a selection the test did not make — the title
 * placeholder is selected when a new one opens, and ending a slideshow leaves
 * the shape it showed selected. Each such layer consumes the next Esc before a
 * document-level handler sees it, which is why a test that presses Esc
 * repeatedly clears the selection first instead of guessing how many layers are
 * left.
 *
 * Presentation-only by nature: GetCurrentController() is the slide's drawing
 * controller, which exists on the slide logic document (sdkjs/slide) and
 * nowhere else. The document and PDF editors do have a WordControl, but their
 * logic document has no drawing controller, and the spreadsheet editor has no
 * WordControl at all, so this does nothing in those three.
 */
export async function clearSelection(editorPage: Page): Promise<void> {
  await editorApi(editorPage, (api) => {
    const logicDoc = api.WordControl && api.WordControl.m_oLogicDocument;
    const controller = logicDoc && logicDoc.GetCurrentController && logicDoc.GetCurrentController();
    if (controller && controller.resetSelection) {
      // resetSelection() replaces the selection object with an empty one — all
      // of groupSelection, chartSelection, textSelection, cropSelection and
      // geometrySelection null — and deselects every selected object, so there
      // is nothing left to null by hand here.
      controller.resetSelection();
    }
  });
}
