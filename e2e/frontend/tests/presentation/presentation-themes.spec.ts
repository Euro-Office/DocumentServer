/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { test, expect } from '@playwright/test';
import { editorApi, openNewEditor } from '../helpers';

// Theme names embedded in sdkjs/slide/themes/src/*.pptx. allthemesgen silently skips unreadable files.
const THEMES = [
  'Blank',
  'Basic',
  'Classic',
  'Official',
  'Green leaf',
  'Lines',
  'Office',
  'Safari',
  'Dotted',
  'Corner',
  'Turtle',
  'Agreement',
  'Alliance',
  'Alphabet',
  'Central Accent',
  'Crystalline',
  'Development',
  'Fluorite',
  'Galaxy',
  'Geometry',
  'Gradient Echo',
  'Leisurely',
  'Luminescentia',
  'Memory Book',
  'Nexus',
  'Prisma',
  'Retro Game',
  'Shades of Aurora',
  'Silent Flow',
  'Spaces and Faces',
  'The Project',
  'The Strategy',
  'Thesis',
  'URBAN',
  'Watercolor light',
  'Wild Nature',
];

test(
  'Presentation editor lists all built-in themes',
  { tag: ['@presentation', '@regression'] },
  async ({ page }) => {
    const { editorPage } = await openNewEditor(page, 'a.try-editor.slide', /\.pptx/);
    const themes = await editorApi(editorPage, () => {
      const w = window as unknown as { AscCommon?: { g_defaultThemes?: string[] } };
      return w.AscCommon?.g_defaultThemes ?? [];
    });

    const missing = THEMES.filter((name) => !themes.includes(name));
    const unexpected = themes.filter((name) => !THEMES.includes(name));
    expect(missing, 'Missing themes').toEqual([]);
    expect(unexpected, 'Unexpected themes').toEqual([]);
    expect(themes).toHaveLength(THEMES.length);
  },
);
