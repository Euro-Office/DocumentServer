/*
 * SPDX-FileCopyrightText: Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

// Helpers specific to the document editor (rulers, the chart editor, and
// other document-only features). Generic editor helpers live in ../helpers.ts.
import { Frame, FrameLocator, Locator, Page, expect } from '@playwright/test';

import { editorFrameEvaluateFn, openRibbonTab } from '../helpers';
import { EDITOR_LOAD } from '../../timeouts';

/**
 * The document view is inset from the editor surface while the rulers take
 * layout space; with the rulers hidden the offsets are zero. Returns null
 * until the editor surface has rendered.
 */
export async function editorViewOffset(
  editorPage: Page,
): Promise<{ left: number; top: number } | null> {
  return editorFrameEvaluateFn<{ left: number; top: number } | null>(editorPage, () => {
    const view = document.querySelector('#id_main_view');
    const sdk = document.querySelector('#editor_sdk');
    if (!view || !sdk) return null;
    const v = (view as HTMLElement).getBoundingClientRect();
    const s = (sdk as HTMLElement).getBoundingClientRect();
    return { left: Math.round(v.left - s.left), top: Math.round(v.top - s.top) };
  });
}

/**
 * Set the "Rulers" checkbox in the document editor's View tab.
 */
export async function setRulersVisible(frame: FrameLocator, visible: boolean): Promise<void> {
  await openRibbonTab(frame, 'view');

  const checkbox = frame.locator('#slot-chk-rulers input[type="checkbox"]');
  if ((await checkbox.isChecked()) !== visible) {
    // The native input is display:none behind its visual label, so setChecked
    // cannot click it; click the label bound to the input — selected by its
    // `for` attribute, not by a styling class — the same spot a user clicks.
    await frame.locator('#slot-chk-rulers label[for]').click();
  }
  await expect(checkbox).toBeChecked({ checked: visible });
}

/**
 * Open the chart editor via Insert > Chart and wait until the embedded
 * spreadsheet editor (diagram mode) is ready in its nested iframe. Returns
 * the chart editor window locator and the embedded editor's frame.
 */
export async function openChartEditor(
  editorPage: Page,
  frame: FrameLocator,
): Promise<{ chartEditor: Locator; frameEditor: Frame }> {
  await openRibbonTab(frame, 'ins');
  await frame.locator('#slot-btn-inschart button').click();
  const chartMenuItem = frame.locator('#id-toolbar-menu-insertchart .item-chartlist').first();
  await expect(chartMenuItem).toBeVisible();
  await chartMenuItem.click();

  const chartEditor = frame.locator('#id-external-diagram-editor');
  await expect(chartEditor).toBeVisible();

  // The embedded spreadsheet editor loads in a nested iframe; its toolbar's
  // "Select data" button exists only in chart mode and signals readiness.
  await expect
    .poll(() => editorPage.frames().some((f) => f.url().includes('/spreadsheeteditor/')), {
      timeout: EDITOR_LOAD,
    })
    .toBe(true);
  const frameEditor = editorPage.frames().find((f) => f.url().includes('/spreadsheeteditor/'))!;
  await expect(frameEditor.locator('#id-toolbar-rtn-edit-chart-data')).toBeVisible({
    timeout: EDITOR_LOAD,
  });
  return { chartEditor, frameEditor };
}
