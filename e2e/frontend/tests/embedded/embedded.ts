// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { expect, type FrameLocator, type Page } from '@playwright/test';
import { EDITOR_IFRAME_ATTACH, EDITOR_LOAD } from '../../timeouts';

export const EDITOR_IFRAME = 'iframe[name="frameEditor"]';

/**
 * Wait until the embedded viewer in `page` has opened its document, and check
 * it loaded the expected embed bundle and raised no warning dialog on the way.
 * Any server warning (forced view, licence, ...) arrives before the document
 * is shown, so checking for the dialog once the preloader is gone is enough.
 */
export async function waitForEmbedReady(page: Page, bundle: RegExp): Promise<FrameLocator> {
  await expect(page.locator(EDITOR_IFRAME)).toBeAttached({ timeout: EDITOR_IFRAME_ATTACH });
  // The frame URL, not its src: a PDF goes through common/index.html, which redirects to its bundle.
  await expect
    .poll(() => page.frame({ name: 'frameEditor' })?.url(), { timeout: EDITOR_LOAD })
    .toMatch(bundle);

  const frame = page.frameLocator(EDITOR_IFRAME);
  await expect(frame.locator('#loading-mask')).toBeHidden({ timeout: EDITOR_LOAD });
  await expect(frame.locator('#dlg-warning')).toHaveCount(0);
  return frame;
}

/** Search the document from the tools menu and return the "n/m" result counter. */
export async function searchInEmbed(frame: FrameLocator, text: string) {
  await frame.locator('#box-tools button').click();
  await frame.locator('#idt-search').click();
  const input = frame.locator('#search-bar-text');
  await expect(input).toBeVisible();
  await input.fill(text);
  await input.press('Enter');
  return frame.locator('#search-bar-results');
}
