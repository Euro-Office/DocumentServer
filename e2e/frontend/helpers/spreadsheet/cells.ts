/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { FrameLocator, Page, expect } from '@playwright/test';
import { MODEL_READ } from '../../timeouts';
import { editorApi, selectCell } from '../../tests/helpers';

/** What the editor holds in one cell, read from the editor's own model. */
export interface CellState {
  /** The stored value: a number as a string (a date is its serial number), text as typed. */
  value: string;
  /** The text the grid displays, after the number format is applied. */
  display: string;
  /** The number format code, e.g. `General`, `0.00%`, `m/d/yyyy`. */
  format: string;
}

/**
 * Read a cell from the editor's model. This is the only way to see a formula's
 * computed value: asc_getCellInfo().asc_getText() returns the formula string.
 * Reads the active sheet unless a sheet index is given.
 */
export async function readCell(
  editorPage: Page,
  address: string,
  sheet?: number,
): Promise<CellState> {
  // editorApi serializes the function, so it cannot see this scope: the address
  // and sheet index are spliced into the body as JSON literals.
  const body = `
    const ws = ${sheet === undefined ? 'api.wb.model.getActiveWs()' : `api.wb.model.getWorksheet(${sheet})`};
    const r = ws.getRange2(${JSON.stringify(address)});
    return {
      value: String(r.getValue()),
      display: String(r.getValueWithFormat()),
      format: String(r.getNumFormatStr()),
    };`;
  // Straight after an open or reopen the workbook model does not exist yet and the
  // read throws; that reads back as `error` in every field so callers can poll on.
  return editorApi(editorPage, new Function('api', body) as (api: unknown) => CellState).catch(
    () => ({ value: 'error', display: 'error', format: 'error' }),
  );
}

/** An expected cell field: exact text, or a pattern the field must match. */
export type CellExpectation = Partial<Record<keyof CellState, string | RegExp>>;

/**
 * Wait until a cell reads back as expected. Edits land asynchronously, so poll.
 * Straight after a reopen the editor can report ready before its workbook model
 * exists (readCell then returns `error`), and under parallel load that took
 * longer than the default 5 s, hence the longer timeout.
 */
export async function expectCell(
  editorPage: Page,
  address: string,
  expected: CellExpectation,
  sheet?: number,
) {
  let last: CellState | undefined;
  try {
    await expect
      .poll(
        async () => {
          last = await readCell(editorPage, address, sheet);
          return (Object.keys(expected) as (keyof CellState)[]).every((key) => {
            const want = expected[key];
            return want instanceof RegExp ? want.test(last![key]) : last![key] === want;
          });
        },
        { timeout: MODEL_READ },
      )
      .toBe(true);
  } catch (error) {
    const want = JSON.stringify(expected, (_, v) => (v instanceof RegExp ? String(v) : v));
    throw new Error(`cell ${address} should match ${want}, last read ${JSON.stringify(last)}`, {
      cause: error,
    });
  }
}

/** Zero-based [firstColumn, firstRow, lastColumn, lastRow] of an address like `B2` or `A1:C4`. */
function parseRange(address: string): [number, number, number, number] {
  const cell = (ref: string): [number, number] => {
    const m = /^([A-Z]+)(\d+)$/.exec(ref);
    if (!m) throw new Error(`not a cell address: ${ref}`);
    const column = [...m[1]].reduce((n, ch) => n * 26 + ch.charCodeAt(0) - 64, 0) - 1;
    return [column, Number(m[2]) - 1];
  };
  const [from, to = from] = address.split(':');
  const [c1, r1] = cell(from);
  const [c2, r2] = cell(to);
  return [c1, r1, c2, r2];
}

/**
 * Select a cell or a range (`B2`, `A1:C4`) through the name box and wait until
 * the editor reports exactly that selection. The name box does not echo a range
 * back, so the selection is read from the editor's model.
 */
export async function focusCell(frame: FrameLocator, address: string) {
  await selectCell(frame, address);
  const want = parseRange(address);
  const page = frame.owner().page();
  await expect
    .poll(
      () =>
        editorApi(page, (api) => {
          const r = api.wb.model.getActiveWs().getSelection().getLast();
          return [r.c1, r.r1, r.c2, r.r2];
        }),
      { timeout: MODEL_READ },
    )
    .toEqual(want);
}

/** Type text into a cell and commit it with Enter. */
export async function typeInCell(
  editorPage: Page,
  frame: FrameLocator,
  address: string,
  text: string,
) {
  await focusCell(frame, address);
  await editorPage.keyboard.type(text);
  await editorPage.keyboard.press('Enter');
}

/** Fill cells downwards from `start`, one value per row (Enter moves the selection down). */
export async function fillColumn(
  editorPage: Page,
  frame: FrameLocator,
  start: string,
  values: string[],
) {
  await focusCell(frame, start);
  for (const v of values) {
    await editorPage.keyboard.type(v);
    await editorPage.keyboard.press('Enter');
  }
}
