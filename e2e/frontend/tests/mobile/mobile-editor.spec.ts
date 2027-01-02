/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { mergeTests } from '@playwright/test';
import { test as ownFileTest, expect } from '../own-file';
import { test as diagnosticsTest } from '../diagnostics';
import { EDITOR_IFRAME_ATTACH } from '../../timeouts';
import { expectMobileEditorLoaded } from '../helpers';

const test = mergeTests(ownFileTest, diagnosticsTest);

// Canvas id differs by engine: doc/presentation use #id_viewer, spreadsheet #ws-canvas.
// PDF excluded: with ?type=mobile, api.js coerces appType to 'word', so a .pdf loads the same
// documenteditor/mobile bundle as docx — there is no PDF-specific mobile path to smoke, and PDF
// was not in the #258 regression set. The Document case already covers that bundle.
// Visio excluded: create-new has no blank vsdx template (fileExt=vsdx 500s). visio/open-visio.spec.ts
// covers the visio mobile bundle by uploading a fixture instead.
const MOBILE_EDITOR_TYPES = [
  { label: 'Document', fileExt: 'docx', canvasSelector: '#id_viewer', tag: '@document' },
  { label: 'Spreadsheet', fileExt: 'xlsx', canvasSelector: '#ws-canvas', tag: '@spreadsheet' },
  { label: 'Presentation', fileExt: 'pptx', canvasSelector: '#id_viewer', tag: '@presentation' },
] as const;

// Remit: verify the mobile build is present and actually renders a document (the #258 class of
// failure). Infra faults such as an unresponsive docservice channel are out of scope — the app
// can go false-ready over a dead channel, which this smoke test deliberately does not catch.
test.describe('Mobile editor smoke', { tag: ['@mobile', '@smoke', '@regression'] }, () => {
  test.use({ viewport: { width: 414, height: 896 } });

  for (const editor of MOBILE_EDITOR_TYPES) {
    // eslint-disable-next-line playwright/valid-test-tags -- tag comes from the table above
    test(`${editor.label} mobile editor loads`, { tag: editor.tag }, async ({ page, ownFile }) => {
      // Catches a JS exception thrown after the shell paints (placeholder gone, canvas
      // visible) — exactly the "deploys but breaks at runtime" (#258) class the other
      // assertions below can't see, since they only check DOM state, not JS health.
      // Registered before goto() so nothing during initial load is missed. Empirically
      // verified against a live container: a planted uncaught exception inside the
      // frameEditor iframe is observed here for all three editors below, and a normal
      // load produces zero of these — so this assertion doesn't need any allowlist.
      const errors: string[] = [];
      page.on('pageerror', (err) => errors.push(err.message));

      // ?type=mobile forces the mobile bundle (bypasses UA sniffing in nodejs/app.js).
      // Opens the test's own blank file by name rather than the create-new route.
      const fileName = await ownFile.create(editor.fileExt);
      await page.goto(`/example/editor?fileName=${encodeURIComponent(fileName)}&type=mobile`);

      const editorIframe = page.locator('iframe[name="frameEditor"]');
      await expect(editorIframe).toBeAttached({ timeout: EDITOR_IFRAME_ATTACH });
      await expect(editorIframe).toHaveAttribute('src', /type=mobile/);

      const frame = page.frameLocator('iframe[name="frameEditor"]');
      await expectMobileEditorLoaded(frame);
      await expect(frame.locator(editor.canvasSelector)).toBeVisible({ timeout: 5_000 });
      expect(errors).toEqual([]);
    });
  }
});
