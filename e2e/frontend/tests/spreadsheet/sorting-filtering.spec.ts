/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import {
  filterBySelectedValue,
  expectColumn,
  fillColumn,
  focusCell,
  hiddenRows,
  toolbarButton,
  toolbarIcon,
  typeInCell,
} from '../../helpers/spreadsheet';
import { expect, test } from '../own-file';

// Sorting, filtering and removing duplicates. Every test uploads its own empty
// workbook, named after the test, and opens only that file (see the ownFile
// fixture), so the tests are independent and can run in parallel.

test.describe(
  'Spreadsheet - sorting and filtering',
  { tag: ['@spreadsheet', '@regression'] },
  () => {
    test('a column sorts ascending and then descending', async ({ ownFile }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Enter 30, 10, 20, 50, 40 in A1:A5, select them and click Sort A to Z, then Sort Z to A. Expect ascending order first and the exact reverse after.',
      });
      const { editorPage, frame } = await ownFile.open('xlsx');
      await fillColumn(editorPage, frame, 'A1', ['30', '10', '20', '50', '40']);

      await focusCell(frame, 'A1:A5');
      await toolbarIcon(frame, 'sort-down').click();
      await expectColumn(editorPage, 'A1', ['10', '20', '30', '40', '50']);

      await toolbarIcon(frame, 'sort-up').click();
      await expectColumn(editorPage, 'A1', ['50', '40', '30', '20', '10']);
    });

    test('sorting by one column keeps every row together', async ({ ownFile }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Enter a Name/Score table with a header row and three people. Select a cell in the Score column and click Sort A to Z. Expect the rows ordered by score, each name still next to its own score, and the header row left in place.',
      });
      const { editorPage, frame } = await ownFile.open('xlsx');
      const rows = [
        ['Name', 'Score'],
        ['Ann', '30'],
        ['Bob', '10'],
        ['Cid', '20'],
      ];
      for (const [i, [name, score]] of rows.entries()) {
        await typeInCell(editorPage, frame, `A${i + 1}`, name);
        await typeInCell(editorPage, frame, `B${i + 1}`, score);
      }

      await focusCell(frame, 'B2');
      await toolbarIcon(frame, 'sort-down').click();

      await expectColumn(editorPage, 'B1', ['Score', '10', '20', '30']);
      await expectColumn(editorPage, 'A1', ['Name', 'Bob', 'Cid', 'Ann']);
    });

    test('blank cells are sorted to the end', async ({ ownFile }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Enter 3, blank, 1, blank, 2 in A1:A5, select them and click Sort A to Z. Expect 1, 2, 3 first and the two blank cells last.',
      });
      const { editorPage, frame } = await ownFile.open('xlsx');
      await fillColumn(editorPage, frame, 'A1', ['3', '', '1', '', '2']);

      await focusCell(frame, 'A1:A5');
      await toolbarIcon(frame, 'sort-down').click();

      await expectColumn(editorPage, 'A1', ['1', '2', '3', '', '']);
    });

    test('filtering by a value hides the rows that do not match', async ({ ownFile }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          "Enter a Name column with Ann, Bob, Ann under a header, right-click an Ann cell and choose Filter > Filter by selected cell's value. Expect the Bob row to be hidden and the Ann rows to stay visible.",
      });
      const { editorPage, frame } = await ownFile.open('xlsx');
      await fillColumn(editorPage, frame, 'A1', ['Name', 'Ann', 'Bob', 'Ann']);

      await filterBySelectedValue(editorPage, frame, 'A2');

      await expect
        .poll(() => hiddenRows(editorPage, [1, 2, 3, 4]))
        .toEqual([false, false, true, false]);
    });

    test('clearing a filter brings every row back', async ({ ownFile }) => {
      test.info().annotations.push({
        type: 'description',
        description:
          'Filter a Name column down to one value, then click Clear Filter on the toolbar. Expect every row to be visible again.',
      });
      const { editorPage, frame } = await ownFile.open('xlsx');
      await fillColumn(editorPage, frame, 'A1', ['Name', 'Ann', 'Bob', 'Ann']);
      await filterBySelectedValue(editorPage, frame, 'A2');
      await expect.poll(() => hiddenRows(editorPage, [3])).toEqual([true]);

      await toolbarIcon(frame, 'clear-filter').click();

      await expect
        .poll(() => hiddenRows(editorPage, [1, 2, 3, 4]))
        .toEqual([false, false, false, false]);
    });

    // DocumentServer#563. Kept @ignore on purpose, unlike the other @known-bug tests: it is
    // not decided yet that this is a bug, because the developers may keep the current
    // behaviour (Smith and smith treated as different values). With test.fail() the test
    // would "expect" a bug that may be intended. Once #563 is settled, either remove this
    // test, or, if it is a bug, drop @ignore like the other known-bug tests.
    test(
      'removing duplicates ignores letter case',
      {
        tag: ['@known-bug', '@ignore'],
        annotation: { type: 'issue', description: 'DocumentServer#563' },
      },
      async ({ ownFile }) => {
        test.fail(true, 'DocumentServer#563: Smith and smith are not treated as duplicates');
        test.info().annotations.push({
          type: 'description',
          description:
            'Enter Smith, smith, Lee in A1:A3, select them and use Data > Remove Duplicates with "My data has headers" unticked. Expect one duplicate to be found and removed (Excel ignores case), leaving Smith and Lee.',
        });
        const { editorPage, frame } = await ownFile.open('xlsx');
        await fillColumn(editorPage, frame, 'A1', ['Smith', 'smith', 'Lee']);

        await focusCell(frame, 'A1:A3');
        await frame.locator('[data-tab="data"]').first().click();
        await toolbarButton(frame, 'rem-duplicates').click();
        const dialog = frame.locator('.asc-window.modal:visible');
        await expect(dialog.locator('#rem-duplicates-dlg-headers input')).not.toBeChecked();
        await dialog.getByRole('button', { name: 'OK' }).click();

        await expectColumn(editorPage, 'A1', ['Smith', 'Lee', '']);
      },
    );
  },
);
