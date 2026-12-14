// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

import { randomUUID } from 'crypto';
import { readFile } from 'fs/promises';
import { createServer, type Server } from 'http';
import type { AddressInfo } from 'net';
import { join } from 'path';
import { test, expect } from '@playwright/test';
import { FIXTURE_TEXT } from '../helpers';
import { searchInEmbed, waitForEmbedReady } from './embedded';

/**
 * A WOPI host opening a file through the discovery's `embedview` action, for a
 * user without edit rights. That is a plain read-only view, so the viewer must
 * open without the "This file is opened in view mode" warning
 * (https://github.com/Euro-Office/DocumentServer/issues/664).
 *
 * The WOPI host is a stub in this process. docservice calls it from inside the
 * container, through E2E_WOPI_HOST (host.docker.internal by default, which
 * global-setup maps for Linux too). The server needs WOPI_ENABLED and
 * ALLOW_PRIVATE_IP_ADDRESS, which global-setup sets on the container it starts.
 */
const WOPI_HOST = process.env.E2E_WOPI_HOST ?? 'host.docker.internal';

let server: Server;
let fixture: Buffer;

test.beforeAll(async () => {
  fixture = await readFile(join(__dirname, '..', '..', 'fixtures', 'fixture.docx'));
  server = createServer((req, res) => {
    const path = new URL(req.url ?? '/', 'http://stub').pathname;
    const fileId = /^\/wopi\/files\/([^/]+)/.exec(path)?.[1];
    if (req.method === 'GET' && fileId && path.endsWith('/contents')) {
      res.writeHead(200, { 'Content-Type': 'application/octet-stream' }).end(fixture);
    } else if (req.method === 'GET' && fileId) {
      res.writeHead(200, { 'Content-Type': 'application/json' }).end(
        JSON.stringify({
          BaseFileName: `${fileId}.docx`,
          OwnerId: 'e2e-owner',
          Size: fixture.length,
          UserId: 'e2e-viewer',
          UserFriendlyName: 'E2E viewer',
          Version: fileId,
          UserCanWrite: false,
        }),
      );
    } else {
      res.writeHead(404).end();
    }
  });
  await new Promise<void>((resolve) => server.listen(0, '0.0.0.0', resolve));
});

test.afterAll(() => new Promise<void>((resolve) => server.close(() => resolve())));

test.describe('Embedded viewer over WOPI', { tag: ['@embedded', '@wopi', '@regression'] }, () => {
  test('a read-only user opens embedview without the view mode warning', async ({ page }) => {
    const discovery = await page.request.get('/hosting/discovery');
    // A server given through E2E_BASE_URL may run without WOPI; the Docker-managed one always has it.
    // eslint-disable-next-line playwright/no-skipped-test
    test.skip(!discovery.ok(), 'WOPI is not enabled on this server');

    const xml = await discovery.text();
    const action = /<action name="embedview" ext="docx" urlsrc="([^"]+)"/.exec(xml);
    expect(action, 'discovery has no embedview action for docx').not.toBeNull();
    // Drop the optional <name=PLACEHOLDER&> parts, as a WOPI host does when it has no value for them.
    const urlsrc = action![1]
      .replace(/&lt;/g, '<')
      .replace(/&gt;/g, '>')
      .replace(/&amp;/g, '&')
      .replace(/<[^>]*>/g, '');
    const { port } = server.address() as AddressInfo;
    const wopiSrc = `http://${WOPI_HOST}:${port}/wopi/files/e2e-embed-${randomUUID()}`;

    // A WOPI host opens the editor by POSTing the access token to the action URL.
    await page.setContent(
      `<form method="post" action="${urlsrc}WOPISrc=${encodeURIComponent(wopiSrc)}">` +
        '<input name="access_token" value="e2e"><input name="access_token_ttl" value="0"></form>',
    );
    await page.locator('form').evaluate((form: HTMLFormElement) => form.submit());

    const frame = await waitForEmbedReady(page, /documenteditor\/embed\//);
    const results = await searchInEmbed(frame, FIXTURE_TEXT.docx);
    await expect(results).toHaveText(/^[1-9]\d*\/\d+$/);
  });
});
