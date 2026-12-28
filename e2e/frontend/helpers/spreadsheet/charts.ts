/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { FrameLocator, Page, expect, test } from '@playwright/test';
import { MODEL_READ, UI_CLICK, UI_OPEN, UI_STEP } from '../../timeouts';
import { editorApi } from '../../tests/helpers';
import { focusCell } from './cells';
import { toolbarButton } from './workbook';

/** The chart groups in the Insert > Chart gallery, by the ids the editor gives them. */
const CHART_GROUPS = {
  column: 'menu-chart-group-bar',
  line: 'menu-chart-group-line',
  pie: 'menu-chart-group-pie',
  bar: 'menu-chart-group-hbar',
  area: 'menu-chart-group-area',
} as const;

export type ChartGroup = keyof typeof CHART_GROUPS;

/** What the editor holds for one chart on the active sheet. */
export interface ChartState {
  /** The editor's class for the plot: `CBarChart` (column), `CLineChart`, `CPieChart`, ... */
  kind: string;
  /** Each series' plotted values, in series order. */
  series: number[][];
  /** Each series' source range as the editor stores it, e.g. `Sheet1!$B$1:$B$3`. */
  ranges: string[];
}

/** Every chart on the active sheet, read from the editor's model. */
export const readCharts = (editorPage: Page): Promise<ChartState[]> =>
  editorApi(editorPage, (api) => {
    // The workbook is not there for a moment after the editor opens.
    if (!api.wb || !api.wb.model) return [];
    const drawings = api.wb.model.getActiveWs().Drawings || [];
    return drawings
      .filter(
        (d: { graphicObject?: { chart?: unknown } }) => d.graphicObject && d.graphicObject.chart,
      )
      .map(
        (d: {
          graphicObject: {
            chart: {
              plotArea: {
                charts: {
                  constructor: { name: string };
                  series: {
                    val: { numRef: { f: string; numCache?: { pts?: { val: number }[] } } };
                  }[];
                }[];
              };
            };
          };
        }) => {
          const plot = d.graphicObject.chart.plotArea.charts[0];
          return {
            kind: plot.constructor.name,
            series: plot.series.map((s) => (s.val.numRef.numCache?.pts || []).map((p) => p.val)),
            ranges: plot.series.map((s) => s.val.numRef.f),
          };
        },
      );
  });

/** Wait until the active sheet holds exactly `count` charts. */
export async function expectChartCount(editorPage: Page, count: number) {
  await expect
    .poll(async () => (await readCharts(editorPage)).length, {
      message: 'charts on the sheet',
      timeout: MODEL_READ,
    })
    .toBe(count);
}

/**
 * Wait until the editor has the data the chart gallery is built from.
 *
 * Now and then the gallery's first opening throws "Common.define.chartData
 * .getChartGroupData is not a function" and the editor shows an error dialog
 * (web-apps#560). Until that is fixed, opening the gallery is held back while the
 * function is missing, and the test is given a warning so every occurrence stays
 * visible in the report. If the function never appears the click goes ahead, and
 * insertChart reports the editor's dialog. Remove this once web-apps#560 is fixed.
 */
async function waitForChartGalleryData(frame: FrameLocator) {
  type EditorWindow = {
    Common?: { define?: { chartData?: { getChartGroupData?: unknown } } };
  };
  const ready = () =>
    frame
      .locator('body')
      .evaluate(
        () =>
          typeof (window as unknown as EditorWindow).Common?.define?.chartData
            ?.getChartGroupData === 'function',
        undefined,
        { timeout: UI_STEP },
      )
      .catch((error: Error) => {
        // Only "not there yet" counts as missing; a closed page is a real error.
        if (/has been closed/.test(error.message)) throw error;
        return false;
      });
  if (await ready()) return;
  let settled = true;
  try {
    await expect.poll(ready, { timeout: UI_STEP }).toBe(true);
  } catch {
    settled = false;
  }
  test.info().annotations.push({
    type: 'warning',
    description: `chart gallery data was missing when the chart was inserted (web-apps#560); ${settled ? 'it appeared after a wait' : 'it never appeared'}`,
  });
}

/**
 * Select `range` and insert the first chart of a gallery group from
 * Insert > Chart. The new chart is left selected.
 */
export async function insertChart(
  frame: FrameLocator,
  range: string,
  group: ChartGroup = 'column',
) {
  await focusCell(frame, range);
  await waitForChartGalleryData(frame);
  const item = frame.locator(`#${CHART_GROUPS[group]} .item`).first();
  // Under load the gallery sometimes does not open on the first click, so a click
  // that leaves it closed is repeated instead of waiting for the test timeout.
  try {
    await expect(async () => {
      if (!(await item.isVisible())) {
        await frame.locator('[data-tab="ins"]').first().click();
        await toolbarButton(frame, 'inschart').click();
      }
      await expect(item).toBeVisible({ timeout: UI_STEP });
    }).toPass({ timeout: UI_OPEN });
  } catch (error) {
    // Now and then the editor itself fails here and raises an error dialog
    // (web-apps#560); say so instead of reporting a gallery that merely did not open.
    const dialog = frame.locator('.asc-window.modal:visible');
    if (await dialog.isVisible()) {
      const text = (await dialog.innerText()).replace(/\s+/g, ' ').trim();
      throw new Error(`the editor showed a dialog instead of the chart gallery: ${text}`, {
        cause: error,
      });
    }
    throw error;
  }
  await item.click({ timeout: UI_CLICK });
}

/** The right-hand Chart settings panel, opened for the selected chart. */
async function openChartSettings(frame: FrameLocator) {
  const panel = frame.locator('#id-chart-settings');
  // The tab toggles the panel, so it is clicked only while the panel is closed, and
  // the pair is retried because a click now and then does not open it.
  await expect(async () => {
    if (!(await panel.isVisible())) await frame.locator('#id-right-menu-chart').click();
    await expect(panel).toBeVisible({ timeout: UI_STEP });
  }).toPass({ timeout: UI_OPEN });
}

/** Change the selected chart's type through the Chart settings panel > Change type. */
export async function changeChartType(frame: FrameLocator, category: string) {
  await openChartSettings(frame);
  await frame.locator('#chart-btn-change-type').click();
  const dialog = frame.locator('.asc-window.modal:visible');
  await dialog.getByText(category, { exact: true }).first().click();
  await dialog.getByRole('button', { name: 'OK' }).click();
  await expect(dialog).toBeHidden();
}

/** Click Switch Row/Column in the Chart settings panel for the selected chart. */
export async function switchChartRowsColumns(frame: FrameLocator) {
  await openChartSettings(frame);
  await frame.locator('#chart-btn-switch').click();
}
