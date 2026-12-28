// SPDX-FileCopyrightText: 2026 Euro-Office contributors
// SPDX-License-Identifier: AGPL-3.0-only

// The waits that depend on the document server, defined once so a slow runner
// is tuned in one place and the per-test budget in playwright.config.ts is
// derived from them instead of drifting out of step.

// The editor iframe appears quickly once the editor page has loaded.
export const EDITOR_IFRAME_ATTACH = 15_000;

// The document behind the iframe has to be converted and loaded, and the first
// opens of a run pay for a cold editor bundle while the other workers do the
// same. 30 s expired on CI for tests that then passed in seconds later in the
// same run.
export const EDITOR_LOAD = 60_000;

// The editor drops the unsaved-changes "*" from its title once the change is
// accepted by the server.
export const DOCUMENT_SAVED = 30_000;

// After a reopen the editor can rebuild its iframe shortly after opening, so
// focus, select and read are retried as a unit within this budget.
export const EDITOR_CONTENT_READ = 30_000;

// docservice writes the file back to storage only a few seconds after the last
// editor disconnects.
export const STORED_FILE_SAVED = 60_000;

// How many times an editor tab is loaded before the covered-surface glitch (see
// waitForEditorReady) is given up on, and how long one click on the editing
// surface may try before the editor is reloaded.
export const EDITOR_LOAD_ATTEMPTS = 3;
export const EDITOR_SURFACE_CLICK = 6_000;

// Opening an editor, reloads included, shares this one budget, so the retries stay
// within about what TEST_TIMEOUT below allows for an open (a reload and the final
// focus can run a few seconds over). A reload is only started while at least
// EDITOR_RELOAD_MIN of it is left, so the editor has time to load again.
export const EDITOR_READY = EDITOR_IFRAME_ATTACH + EDITOR_LOAD;
export const EDITOR_RELOAD_MIN = 15_000;

// The spreadsheet regression helpers: how long a read of the editor's model may
// be retried, how long one UI step (a menu entry, a gallery item) gets to show,
// how long a menu, gallery or panel that sometimes does not open on the first
// click is retried, and how long a click on an item that is showing may take.
export const MODEL_READ = 20_000;
export const UI_STEP = 3_000;
export const UI_OPEN = 30_000;
export const UI_CLICK = 10_000;

// One test opens at most two editors (create the file, then reopen it from the
// list); the slack covers the typing and assertions around them.
const TEST_SLACK = 30_000;
export const TEST_TIMEOUT = 2 * EDITOR_READY + TEST_SLACK;

// How often a stored file is read while checking that it does not change.
export const STORED_FILE_POLL_INTERVAL = 1_000;

// How long to watch for a save that must not happen: docservice waits
// savetimeoutdelay (5 s by default) after an editor disconnects before it saves,
// and the conversion follows.
export const FINAL_SAVE_QUIET_PERIOD = 15_000;

// A final-save test opens up to three editors and opens each again after saving:
// six opens, a save wait per editor and one storage wait.
export const FINAL_SAVE_TEST_TIMEOUT =
  6 * (EDITOR_IFRAME_ATTACH + EDITOR_LOAD) +
  3 * DOCUMENT_SAVED +
  STORED_FILE_SAVED +
  FINAL_SAVE_QUIET_PERIOD +
  TEST_SLACK;
