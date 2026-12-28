/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { FrameLocator, Page, expect } from '@playwright/test';
import { MODEL_READ, UI_OPEN, UI_STEP } from '../../timeouts';
import { editorApi } from '../../tests/helpers';
import { focusCell, readCell } from './cells';

// The editor runs in English in these tests, so menu entries and dialog buttons
// are matched by their English text. Toolbar buttons are matched by id where the
// editor gives one.

/**
 * A toolbar icon button by its name, e.g. `sort-down` or `clear-filter`. These
 * buttons have ids with a space in them (`id-toolbar-toolbar__icon btn-sort-down0`),
 * so they are matched on the part that names them. Only the visible one counts:
 * the Home and Data tabs each carry a copy.
 */
export const toolbarIcon = (frame: FrameLocator, name: string) =>
  frame.locator(`[id*="btn-${name}"]:visible`).first();

/** Values of `count` cells going down from `start` (e.g. `A1`), as the model holds them. */
export async function readColumn(editorPage: Page, start: string, count: number) {
  const match = /^([A-Z]+)(\d+)$/.exec(start);
  if (!match) throw new Error(`not a cell address: ${start}`);
  const [, letters, firstRow] = match;
  const values: string[] = [];
  for (let i = 0; i < count; i++) {
    values.push((await readCell(editorPage, `${letters}${Number(firstRow) + i}`)).value);
  }
  return values;
}

/** Wait until the cells going down from `start` hold exactly `expected` (blank cells as ''). */
export async function expectColumn(editorPage: Page, start: string, expected: string[]) {
  await expect
    .poll(() => readColumn(editorPage, start, expected.length), {
      message: `column from ${start}`,
      timeout: MODEL_READ,
    })
    .toEqual(expected);
}

/**
 * Whether each of the given 1-based rows is hidden (by a filter or by hiding the row).
 * The function is built with `new Function` because editorApi serializes it and so
 * cannot see this scope: the rows are spliced in as a JSON literal.
 */
export const hiddenRows = (editorPage: Page, rows: number[]) =>
  editorApi(
    editorPage,
    new Function(
      'api',
      `const ws = api.wb.model.getActiveWs();
       return ${JSON.stringify(rows)}.map((row) => ws.getRowHidden(row - 1));`,
    ) as (api: unknown) => boolean[],
  );

/**
 * Right-click a cell and pick an entry from the context menu, following
 * submenus: `['Filter', "Filter by selected cell's value"]` hovers Filter and
 * then clicks the second entry. The grid is a canvas, so the click point comes
 * from the editor's own report of where the active cell is drawn.
 */
export async function chooseFromCellMenu(
  editorPage: Page,
  frame: FrameLocator,
  cell: string,
  path: string[],
) {
  // A range (`A1:A3`) is selected as a whole and its first cell is right-clicked.
  await focusCell(frame, cell);
  // A drawing (a chart, say) can still be selected after the name box has moved the
  // cell selection, and the right-click would then open the drawing's menu.
  await editorPage.keyboard.press('Escape');

  const entry = (text: string) =>
    frame
      .locator('.dropdown-menu:visible a:visible')
      .filter({ hasText: new RegExp(`^${text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')}$`) })
      .first();

  // A right-click now and then does not open the menu (the editor was still
  // settling), so repeat it until the first entry shows.
  await expect(async () => {
    const rect = await editorApi(editorPage, (api) => {
      const r = api.asc_getActiveCellCoord();
      return [r.asc_getX(), r.asc_getY(), r.asc_getWidth(), r.asc_getHeight()];
    });
    const surface = await frame.locator('#editor_sdk').boundingBox();
    if (!surface) throw new Error('editor surface has no bounding box');
    await editorPage.mouse.click(
      surface.x + rect[0] + rect[2] / 2,
      surface.y + rect[1] + rect[3] / 2,
      { button: 'right' },
    );
    await expect(entry(path[0])).toBeVisible({ timeout: UI_STEP });
  }).toPass({ timeout: UI_OPEN });

  for (const [i, text] of path.entries()) {
    await expect(entry(text)).toBeVisible();
    if (i < path.length - 1) await entry(text).hover();
    else await entry(text).click();
  }
}

/** Filter a column by the value of one cell: right-click it and choose Filter > Filter by selected cell's value. */
export const filterBySelectedValue = (editorPage: Page, frame: FrameLocator, cell: string) =>
  chooseFromCellMenu(editorPage, frame, cell, ['Filter', "Filter by selected cell's value"]);
