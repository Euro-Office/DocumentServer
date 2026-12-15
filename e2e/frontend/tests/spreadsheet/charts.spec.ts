/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import type { FrameLocator, Page } from '@playwright/test';
import { downloadStoredFile, saveAndReopen, saveAndWaitForServer } from '../helpers';
import {
  changeChartType,
  chooseFromCellMenu,
  expect,
  expectCell,
  expectChartCount,
  fillColumn,
  insertChart,
  openOwnSpreadsheet,
  readCharts,
  renameSheet,
  switchChartRowsColumns,
  test,
  typeInCell,
} from '../../helpers/spreadsheet';

// Charts. Every test uploads its own empty workbook, named after the test, and
// opens only that file (see openOwnSpreadsheet), so the tests are independent
// and can run in parallel. Charts are read back from the editor's model (see
// readCharts): the plot type, each series' values and each series' source range.

/** Two columns of three numbers in A1:B3: 1,2,3 and 4,5,6. */
async function fillTwoColumns(editorPage: Page, frame: FrameLocator) {
  await fillColumn(editorPage, frame, 'A1', ['1', '2', '3']);
  await fillColumn(editorPage, frame, 'B1', ['4', '5', '6']);
}

test.describe('Spreadsheet - charts', { tag: ['@spreadsheet', '@regression'] }, () => {
  test('a column chart is inserted from a data range', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Enter 1, 2, 3 in A1:A3 and 4, 5, 6 in B1:B3, select them and insert a column chart from Insert > Chart. Expect one chart on the sheet, plotted as a column chart with two series holding the two columns.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);

    await insertChart(frame, 'A1:B3');

    await expectChartCount(editorPage, 1);
    const [chart] = await readCharts(editorPage);
    expect(chart.kind).toBe('CBarChart');
    expect(chart.series).toEqual([
      [1, 2, 3],
      [4, 5, 6],
    ]);
  });

  test('inserting a chart leaves the source cells unchanged', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart from A1:B3. Expect all six source cells to hold exactly what was typed.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);

    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);

    for (const [cell, value] of Object.entries({
      A1: '1',
      A2: '2',
      A3: '3',
      B1: '4',
      B2: '5',
      B3: '6',
    })) {
      await expectCell(editorPage, cell, { value });
    }
  });

  test('a pie chart is inserted from a single column', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Enter 1, 2, 3 in A1:A3, select them and insert a pie chart. Expect one pie chart with one series holding the three values.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillColumn(editorPage, frame, 'A1', ['1', '2', '3']);

    await insertChart(frame, 'A1:A3', 'pie');

    await expectChartCount(editorPage, 1);
    const [chart] = await readCharts(editorPage);
    expect(chart.kind).toBe('CPieChart');
    expect(chart.series).toEqual([[1, 2, 3]]);
  });

  // Known bug sdkjs#359: Change type resets the series orientation.
  test(
    'changing the chart type keeps the data',
    {
      tag: ['@known-bug', '@ignore'],
      annotation: { type: 'issue', description: 'sdkjs#359' },
    },
    async ({ page, ownFiles }) => {
      test.fail(true, 'sdkjs#359: changing the type from column to line turns 2 series into 3');
      test.info().annotations.push({
        type: 'description',
        description:
          'Insert a column chart from A1:B3, then use Chart settings > Change type to switch it to a line chart. Expect a line chart plotting the same two series, [1,2,3] and [4,5,6].',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
      await fillTwoColumns(editorPage, frame);
      await insertChart(frame, 'A1:B3');
      await expectChartCount(editorPage, 1);

      await changeChartType(frame, 'Line');

      await expect.poll(async () => (await readCharts(editorPage))[0]?.kind).toBe('CLineChart');
      const [chart] = await readCharts(editorPage);
      expect(chart.series).toEqual([
        [1, 2, 3],
        [4, 5, 6],
      ]);
    },
  );

  test('changing a source cell updates the chart', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart from A1:B3, then change A1 from 1 to 9. Expect the first series to read 9, 2, 3 without touching the chart.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);
    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);

    await typeInCell(editorPage, frame, 'A1', '9');

    await expect.poll(async () => (await readCharts(editorPage))[0]?.series[0]).toEqual([9, 2, 3]);
  });

  test('switching rows and columns swaps the series', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart from A1:B3 (two series of three points), then click Switch Row/Column in Chart settings. Expect three series of two points: [1,4], [2,5] and [3,6].',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);
    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);

    await switchChartRowsColumns(frame);

    await expect
      .poll(async () => (await readCharts(editorPage))[0]?.series)
      .toEqual([
        [1, 4],
        [2, 5],
        [3, 6],
      ]);
  });

  test('deleting a chart removes it and undo brings it back', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart, press Delete while it is selected, then Ctrl+Z. Expect the chart to disappear and then to come back with the same data.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);
    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);
    const [before] = await readCharts(editorPage);

    await editorPage.keyboard.press('Delete');
    await expectChartCount(editorPage, 0);

    await editorPage.keyboard.press('Control+z');
    await expectChartCount(editorPage, 1);
    expect((await readCharts(editorPage))[0]).toEqual(before);
  });

  test('undo removes an inserted chart and redo brings it back', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart, press Ctrl+Z, then Ctrl+Y. Expect the chart to be removed by undo and restored by redo.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    await fillTwoColumns(editorPage, frame);
    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);

    await editorPage.keyboard.press('Control+z');
    await expectChartCount(editorPage, 0);

    await editorPage.keyboard.press('Control+y');
    await expectChartCount(editorPage, 1);
  });

  test('a chart survives save, close and reopen', async ({ page, ownFiles }) => {
    test.info().annotations.push({
      type: 'description',
      description:
        'Insert a chart from A1:B3, save, close the editor and reopen the stored file. Expect one chart of the same type with the same series and source ranges.',
    });
    const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
    const blank = await downloadStoredFile(page, editorPage.url());
    await fillTwoColumns(editorPage, frame);
    await insertChart(frame, 'A1:B3');
    await expectChartCount(editorPage, 1);
    const [before] = await readCharts(editorPage);

    await saveAndWaitForServer(editorPage);
    const reopened = await saveAndReopen(page, editorPage, blank);

    await expectChartCount(reopened.editorPage, 1);
    expect((await readCharts(reopened.editorPage))[0]).toEqual(before);
  });

  // Known bug sdkjs#180.
  test(
    'a chart can be inserted on a sheet whose name contains a comma',
    { tag: ['@known-bug', '@ignore'], annotation: { type: 'issue', description: 'sdkjs#180' } },
    async ({ page, ownFiles }) => {
      test.fail(true, 'sdkjs#180: "ERROR! Invalid cell range" for a sheet named A,B');
      test.info().annotations.push({
        type: 'description',
        description:
          'Rename the sheet to A,B, type numbers in A1:B5, select them and insert a chart. Expect the chart to be inserted with no "Invalid cell range" error.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
      await renameSheet(editorPage, 'A,B');
      await fillColumn(editorPage, frame, 'A1', ['1', '2', '3', '4', '5']);
      await fillColumn(editorPage, frame, 'B1', ['6', '7', '8', '9', '10']);

      await insertChart(frame, 'A1:B5');

      await expectChartCount(editorPage, 1);
      await expect(frame.locator('.asc-window.modal:visible')).toHaveCount(0);
    },
  );

  // Known bug DocumentServer#557.
  test(
    'a chart follows its data when empty rows above it are deleted',
    {
      tag: ['@known-bug', '@ignore'],
      annotation: { type: 'issue', description: 'DocumentServer#557' },
    },
    async ({ page, ownFiles }) => {
      test.fail(true, 'DocumentServer#557: the chart range does not move with its data');
      test.info().annotations.push({
        type: 'description',
        description:
          'Put 1 to 6 in A5:A10 and 7 to 12 in B5:B10, insert a chart from them, then delete the empty rows 1 to 3. Expect the chart to show the same values and its source ranges to move up to rows 2 to 7.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
      await fillColumn(editorPage, frame, 'A5', ['1', '2', '3', '4', '5', '6']);
      await fillColumn(editorPage, frame, 'B5', ['7', '8', '9', '10', '11', '12']);
      await insertChart(frame, 'A5:B10');
      await expectChartCount(editorPage, 1);

      await chooseFromCellMenu(editorPage, frame, 'A1:A3', ['Delete', 'Entire row']);

      await expect
        .poll(async () => (await readCharts(editorPage))[0]?.ranges)
        .toEqual(['Sheet1!$A$2:$A$7', 'Sheet1!$B$2:$B$7']);
      expect((await readCharts(editorPage))[0].series).toEqual([
        [1, 2, 3, 4, 5, 6],
        [7, 8, 9, 10, 11, 12],
      ]);
    },
  );

  // Known bug DocumentServer#557.
  test(
    'a chart follows its data when an empty column to its left is deleted',
    {
      tag: ['@known-bug', '@ignore'],
      annotation: { type: 'issue', description: 'DocumentServer#557' },
    },
    async ({ page, ownFiles }) => {
      test.fail(true, 'DocumentServer#557: the chart range does not move with its data');
      test.info().annotations.push({
        type: 'description',
        description:
          'Put 1 to 3 in B1:B3 and 4 to 6 in C1:C3 (column A empty), insert a chart from them, then delete column A. Expect the chart to show the same values and its source ranges to move left to columns A and B.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
      await fillColumn(editorPage, frame, 'B1', ['1', '2', '3']);
      await fillColumn(editorPage, frame, 'C1', ['4', '5', '6']);
      await insertChart(frame, 'B1:C3');
      await expectChartCount(editorPage, 1);

      await chooseFromCellMenu(editorPage, frame, 'A1', ['Delete', 'Entire column']);

      await expect
        .poll(async () => (await readCharts(editorPage))[0]?.ranges)
        .toEqual(['Sheet1!$A$1:$A$3', 'Sheet1!$B$1:$B$3']);
      expect((await readCharts(editorPage))[0].series).toEqual([
        [1, 2, 3],
        [4, 5, 6],
      ]);
    },
  );
});
