/*
 * SPDX-License-Identifier: AGPL-3.0-only
 * SPDX-FileCopyrightText: Euro-Office contributors
 */

import { spawnSync } from 'child_process';
import { CONTAINER_NAME, HOST_PORT } from './constants';

const IMAGE = process.env.E2E_IMAGE ?? 'euro-office/documentserver:latest';
const TIMEOUT_MS = 5 * 60 * 1000;
const POLL_INTERVAL_MS = 3000;

async function pollUntil(
  label: string,
  url: string,
  isReady: (res: Response) => Promise<boolean>,
  timeoutMs: number,
): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    assertContainerRunning();
    try {
      if (await isReady(await fetch(url))) {
        console.log(`[global-setup] ${label} passed`);
        return;
      }
    } catch {
      // Not ready yet — swallow connection errors and retry
    }
    await new Promise((resolve) => setTimeout(resolve, POLL_INTERVAL_MS));
  }
  throw new Error(
    `[global-setup] Timed out after ${timeoutMs / 1000}s waiting for ${label} at ${url}`,
  );
}

// A container whose entrypoint failed never gets healthy: stop waiting and
// show why, instead of timing out minutes later.
function assertContainerRunning(): void {
  if (process.env.E2E_DOCKER_MANAGED !== 'true') return;
  const state = spawnSync('docker', ['inspect', '-f', '{{.State.Running}}', CONTAINER_NAME], {
    encoding: 'utf8',
  });
  if (state.stdout.trim() === 'true') return;
  const logs = spawnSync('docker', ['logs', '--tail', '50', CONTAINER_NAME], { encoding: 'utf8' });
  throw new Error(
    `[global-setup] container ${CONTAINER_NAME} stopped during startup. Last log lines:\n` +
      `${logs.stdout}${logs.stderr}`,
  );
}

// The editors cannot load without the font list that the entrypoint generates
// into sdkjs. Without it every test would time out on the loading screen.
function assertFontsGenerated(): void {
  const check = spawnSync(
    'docker',
    [
      'exec',
      CONTAINER_NAME,
      'sh',
      '-c',
      'test -s /var/www/*/documentserver/sdkjs/common/AllFonts.js',
    ],
    { encoding: 'utf8' },
  );
  if (check.status !== 0) {
    throw new Error(
      '[global-setup] sdkjs/common/AllFonts.js is missing or empty in the container: font ' +
        'generation failed, the editors would not load. See server-logs/container.log.',
    );
  }
  console.log('[global-setup] AllFonts.js generated');
}

// Succeeds once something accepts TCP connections on 127.0.0.1:HOST_PORT
// inside the container. Uses bash's /dev/tcp so it needs no curl/nc in the image.
async function waitForForwarder(timeoutMs = 10_000): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  let lastError = '';
  while (Date.now() < deadline) {
    const probe = spawnSync(
      'docker',
      ['exec', CONTAINER_NAME, 'bash', '-c', `exec 3<>/dev/tcp/127.0.0.1/${HOST_PORT}`],
      { stdio: 'pipe', encoding: 'utf8' },
    );
    if (probe.status === 0) {
      console.log(`[global-setup] port forwarder listening on 127.0.0.1:${HOST_PORT}`);
      return;
    }
    lastError = probe.stderr.trim();
    await new Promise((resolve) => setTimeout(resolve, 500));
  }
  throw new Error(
    `[global-setup] port forwarder is not listening on 127.0.0.1:${HOST_PORT} inside ` +
      `${CONTAINER_NAME} after ${timeoutMs / 1000}s (socat missing or port already in use?)` +
      (lastError ? `:\n${lastError}` : ''),
  );
}

export default async function globalSetup(): Promise<void> {
  if (process.env.E2E_BASE_URL) {
    // Running against a pre-existing server — skip Docker
    console.log(`[global-setup] Using existing server at ${process.env.E2E_BASE_URL}`);
    return;
  }

  // Remove any leftover container from a previous run (idempotent)
  spawnSync('docker', ['rm', '-f', CONTAINER_NAME], { stdio: 'ignore' });

  console.log(`[global-setup] Starting container ${CONTAINER_NAME} from ${IMAGE}...`);
  const result = spawnSync(
    'docker',
    [
      'run',
      '-d',
      '--name',
      CONTAINER_NAME,
      '-p',
      `${HOST_PORT}:80`,
      '-e',
      'EXAMPLE_ENABLED=true',
      // The WOPI specs run their own WOPI host next to the tests, which the
      // container reaches through host.docker.internal: a private address.
      '-e',
      'WOPI_ENABLED=true',
      '-e',
      'ALLOW_PRIVATE_IP_ADDRESS=true',
      '--add-host',
      'host.docker.internal:host-gateway',
      IMAGE,
    ],
    { stdio: 'pipe', encoding: 'utf8' },
  );

  if (result.status !== 0) {
    throw new Error(`[global-setup] docker run failed:\n${result.stderr}`);
  }

  // docservice sends saved files back to the example app at the address the
  // browser used (127.0.0.1:HOST_PORT), but inside the container nginx only
  // listens on 80. Without this forwarder every save-back is refused and the
  // file ends up in docservice's "forgotten" folder instead of storage.
  // Workaround for https://github.com/Euro-Office/DocumentServer/issues/157;
  // remove it once callback URLs no longer depend on the browser-visible port.
  if (HOST_PORT === 80) {
    // nginx already listens on 80 inside the container, so callbacks reach it
    // directly and a forwarder would only fail with "address already in use".
    console.log('[global-setup] HOST_PORT is 80, port forwarder not needed');
  } else {
    const forward = spawnSync(
      'docker',
      [
        'exec',
        '-d',
        CONTAINER_NAME,
        'socat',
        `TCP-LISTEN:${HOST_PORT},bind=127.0.0.1,fork,reuseaddr`,
        'TCP:127.0.0.1:80',
      ],
      { stdio: 'pipe', encoding: 'utf8' },
    );
    if (forward.status !== 0) {
      throw new Error(`[global-setup] could not start the port forwarder:\n${forward.stderr}`);
    }
    // `exec -d` returns once the process is spawned, not once it is listening,
    // so a socat that exits straight away (port in use, binary missing) would
    // go unnoticed. Probe the port from inside the container instead.
    await waitForForwarder();
  }

  process.env.E2E_BASE_URL = `http://localhost:${HOST_PORT}`;
  // Signal teardown that we own the container
  process.env.E2E_DOCKER_MANAGED = 'true';

  console.log(`[global-setup] Container ID: ${result.stdout.trim().slice(0, 12)}`);
  console.log(`[global-setup] Waiting for healthcheck (up to ${TIMEOUT_MS / 1000}s)...`);

  // /healthcheck reflects docservice readiness only. The example app is a
  // separate supervised process, so also wait for /example/ to stop 502ing
  // before the first test navigates there.
  await pollUntil(
    'healthcheck',
    `${process.env.E2E_BASE_URL}/healthcheck`,
    async (res) => (await res.text()).trim() === 'true',
    TIMEOUT_MS,
  );
  await pollUntil(
    'example app',
    `${process.env.E2E_BASE_URL}/example/`,
    async (res) => res.ok,
    TIMEOUT_MS,
  );
  assertFontsGenerated();
}
