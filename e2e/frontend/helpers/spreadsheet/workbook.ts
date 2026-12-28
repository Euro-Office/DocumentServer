/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { FrameLocator, Page } from '@playwright/test';
import { editorApi } from '../../tests/helpers';

/** A toolbar button by its slot id, e.g. `percents` for #slot-btn-percents. */
export const toolbarButton = (frame: FrameLocator, slot: string) =>
  frame.locator(`#slot-btn-${slot} button, button#slot-btn-${slot}`).first();

/**
 * Rename the active sheet. Test setup only: the editor offers no stable handle
 * for the sheet tab's rename box, and what the tests check is what the sheet's
 * new name does to other features, not the rename itself.
 */
export const renameSheet = (editorPage: Page, name: string) =>
  editorApi(
    editorPage,
    new Function('api', `api.asc_renameWorksheet(${JSON.stringify(name)});`) as (
      api: unknown,
    ) => void,
  );
