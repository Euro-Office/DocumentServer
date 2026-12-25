/*
 * SPDX-FileCopyrightText: Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

// Helpers specific to the presentation editor (the slideshow). Generic editor
// helpers live in ../helpers.ts.
import { FrameLocator, Page, expect } from '@playwright/test';

import { editorFrameEvaluateFn } from '../helpers';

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
