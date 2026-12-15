/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { downloadStoredFile, saveAndReopen, saveAndWaitForServer } from '../helpers';
import {
  expectCell,
  focusCell,
  openOwnSpreadsheet,
  readCell,
  toolbarButton,
  typeInCell,
  expect,
  test,
} from '../../helpers/spreadsheet';

// Number formats and dates. Every test uploads its own empty workbook, named
// after the test, and opens only that file (see openOwnSpreadsheet), so the
// tests are independent and can run in parallel. Values are read from the
// editor's model (see readCell), which gives the stored value, the displayed
// text and the number format separately.

test.describe(
  'Spreadsheet - number formats and dates',
  { tag: ['@spreadsheet', '@regression'] },
  () => {
    test('a typed date is stored as a date and shown as a date', async ({ page, ownFiles }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Type 1/2/2024 into A1. Expect the stored value to be the date serial 45293 and the cell to use a date number format.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await typeInCell(editorPage, frame, 'A1', '1/2/2024');

      await expectCell(editorPage, 'A1', { value: '45293', display: '1/2/2024', format: /y/ });
    });

    test('percent formatting changes the display, not the stored value', async ({
      page,
      ownFiles,
    }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Type 0.256 into A1 and click Percent Style. Expect the cell to show 26% while the stored value stays 0.256.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await typeInCell(editorPage, frame, 'A1', '0.256');
      await focusCell(frame, 'A1');
      await toolbarButton(frame, 'percents').click();

      await expectCell(editorPage, 'A1', { value: '0.256', display: '26%' });
    });

    test('currency formatting shows the currency symbol and two decimals', async ({
      page,
      ownFiles,
    }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Type 1234.5 into A1 and click Currency Style. Expect a currency symbol and two decimals, for example $1,234.50. The stored value stays 1234.5.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await typeInCell(editorPage, frame, 'A1', '1234.5');
      await focusCell(frame, 'A1');
      await toolbarButton(frame, 'currency').click();

      await expectCell(editorPage, 'A1', {
        value: '1234.5',
        display: /[$€£]\s?1,?234\.50|1,?234\.50\s?[$€£]/,
      });
    });

    test('a leading apostrophe keeps a number as text with its leading zeros', async ({
      page,
      ownFiles,
    }) => {
      test.info().annotations.push({
        type: 'description',
        description: "Type '0012 into A1. Expect the cell to hold the text 0012, zeros kept.",
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await typeInCell(editorPage, frame, 'A1', "'0012");

      await expectCell(editorPage, 'A1', { value: '0012', display: '0012' });
    });

    test('text typed into a number-formatted cell is kept as text without a crash', async ({
      page,
      ownFiles,
    }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Format A1 as Percent, then type 1/0/abc. Expect the text to be stored and not turned into a number.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await focusCell(frame, 'A1');
      await toolbarButton(frame, 'percents').click();
      await typeInCell(editorPage, frame, 'A1', '1/0/abc');

      // The editor appends the % when text is typed into a Percent cell, so the
      // stored text is `1/0/abc%`. Excel keeps the text as typed, so either form passes.
      await expectCell(editorPage, 'A1', { value: /^1\/0\/abc%?$/ });
    });

    test('the editor stays usable after text is typed into a percent cell', async ({
      page,
      ownFiles,
    }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Format A1 as Percent and type 1/0/abc, then type 5 into B1. Expect B1 to take the edit and no error dialog to appear.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

      await focusCell(frame, 'A1');
      await toolbarButton(frame, 'percents').click();
      await typeInCell(editorPage, frame, 'A1', '1/0/abc');
      await typeInCell(editorPage, frame, 'B1', '5');

      await expectCell(editorPage, 'B1', { value: '5' });
      await expect(frame.locator('.asc-window.modal')).toHaveCount(0);
    });

    test('values and formats survive save, close and reopen', async ({ page, ownFiles }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Enter a date in A1 and 0.256 formatted as Percent in A2, save, close the editor and reopen the stored file. Expect both values and both formats unchanged.',
      });
      const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);
      const before = await downloadStoredFile(page, editorPage.url());

      await typeInCell(editorPage, frame, 'A1', '1/2/2024');
      await typeInCell(editorPage, frame, 'A2', '0.256');
      await focusCell(frame, 'A2');
      await toolbarButton(frame, 'percents').click();
      await expectCell(editorPage, 'A2', { display: /%$/ });
      const dateFormat = (await readCell(editorPage, 'A1')).format;
      const percentFormat = (await readCell(editorPage, 'A2')).format;
      // Reopening must keep the formats, so they have to be real ones to begin with.
      expect(dateFormat).toMatch(/y/);
      expect(percentFormat).toMatch(/%/);

      await saveAndWaitForServer(editorPage);
      const reopened = await saveAndReopen(page, editorPage, before);

      await expectCell(reopened.editorPage, 'A1', { value: '45293', format: dateFormat });
      await expectCell(reopened.editorPage, 'A2', { value: '0.256', format: percentFormat });
    });

    // Known bug DocumentServer#566.
    test(
      'a PMT result is not formatted with the ruble sign',
      {
        tag: ['@known-bug', '@ignore'],
        annotation: { type: 'issue', description: 'DocumentServer#566' },
      },
      async ({ page, ownFiles }) => {
        test.fail(true, 'DocumentServer#566: the PMT result picks up the ruble currency format');
        test.info().annotations.push({
          type: 'description',
          description:
            'With English (US) as editor language, enter =PMT(0.05/12,36,-10000) in A1. Expect 299.71 as a plain number or with $, never with the ruble sign.',
        });
        const { editorPage, frame } = await openOwnSpreadsheet(page, ownFiles);

        await typeInCell(editorPage, frame, 'A1', '=PMT(0.05/12,36,-10000)');

        await expectCell(editorPage, 'A1', { value: /^299\.71/ });
        const { display, format } = await readCell(editorPage, 'A1');
        expect(display).toMatch(/299\.71/);
        expect(display + format).not.toContain('₽');
      },
    );
  },
);
