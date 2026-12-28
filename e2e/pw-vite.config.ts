/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

/**
 * Playwright config for runs against the Vite dev server (develop/vite),
 * which serves the unbundled web-apps/sdkjs frontend from this checkout and
 * proxies backend calls to an already-running DocumentServer
 * (VITE_BACKEND, default http://localhost:80).
 *
 * Unlike frontend/playwright.config.ts this does NOT start a Docker
 * container in globalSetup: the dev container already runs the server on
 * port 80. Vite itself is started by Playwright's webServer below, so a
 * single `npx playwright test -c pw-vite.config.ts` brings up the whole
 * frontend stack.
 */

import { defineConfig, devices } from '@playwright/test';
import base from './frontend/playwright.config';

export default defineConfig({
  ...base,
  testDir: './frontend/tests',
  // The Docker-container global setup does not apply here: the backend is
  // expected to be running already (dev container port 80).
  globalSetup: undefined,
  globalTeardown: undefined,
  use: { ...base.use, baseURL: process.env.E2E_VITE_URL ?? 'http://localhost:5173' },
  projects: [
    {
      name: 'chromium',
      use: {
        ...devices['Desktop Chrome'],
        launchOptions: { args: ['--no-sandbox', '--disable-dev-shm-usage'] },
      },
    },
  ],
  webServer: {
    command: 'npm run dev',
    cwd: '../develop/vite',
    url: 'http://localhost:5173/healthcheck',
    reuseExistingServer: !process.env.CI,
    timeout: 120_000,
    env: { VITE_BACKEND: process.env.VITE_BACKEND ?? 'http://localhost:80' },
  },
});
