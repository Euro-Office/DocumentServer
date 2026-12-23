# Euro-Office E2E tests

Browser-level end-to-end tests for Euro-Office DocumentServer, built on [Playwright Test](https://playwright.dev/docs/intro). They exercise the example app and the Document, Spreadsheet, Presentation and PDF form editors (plus a mobile smoke test) against a running server.

## Contents

- [Repository layout](#repository-layout)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Running the tests](#running-the-tests)
- [Test tags](#test-tags)
- [Code quality](#code-quality)

## Repository layout

```
e2e/
├── frontend/
│   ├── playwright.config.ts   Playwright configuration (single `chromium` project, 4 workers)
│   ├── constants.ts           Host port, container name, default base URL
│   ├── global-setup.ts        Starts the Docker container, waits for readiness
│   ├── global-teardown.ts     Saves the server logs, then removes the container
│   ├── timeouts.ts            The editor wait timeouts and the per-test timeout derived from them
│   ├── fixtures/              fixture.* (one known string each), and make-fixtures.py which writes them
│   ├── helpers/spreadsheet/   Helpers the spreadsheet regression specs share, see below
│   └── tests/
│       ├── document/          create-, save-, edit-, open-, delete-document, document-editing, save-copy-as
│       ├── spreadsheet/       create-, save-, edit-, open-, delete-spreadsheet, spreadsheet-formula,
│       │                      number-formats-dates, sorting-filtering, charts
│       ├── presentation/      create-, save-, edit-, open-, delete-presentation, presentation-slides
│       ├── pdf-form/          create-, save-, edit-, delete-pdf-form, open-pdf
│       ├── mobile/            mobile-editor
│       ├── example-page.spec.ts
│       ├── own-file.ts                   The `ownFile` fixture: each test's own uploaded, uniquely named file
│       ├── accessibility.spec.ts         axe WCAG 2.2 AA scans of the editors, report only, run on demand (`@a11y`)
│       ├── final-save.spec.ts            Final save with several editors closed together, an early reopen and two tabs
│       ├── stored-file-delete.suite.ts   The deletion scenario the four delete-* specs share
│       ├── open-stored-fixture.suite.ts  The scenario the four open-* specs share
│       └── helpers.ts         Shared editor, stored-file, fixture-upload and content-reading
│                              helpers used by every spec
├── eslint.config.mjs          ESLint rules (typescript-eslint + Playwright plugin)
├── .prettierrc.json           Prettier rules
├── .editorconfig              Indentation and line endings
└── .gitignore                 Also read by Prettier, which ignores the generated folders
```

The `create-*` specs and `example-page.spec.ts` cover the create-new route (`?fileExt=`); the
`save-*`, `edit-*`, `open-*` and `delete-*` specs cover a file that is already on the
server (`?fileName=`), reached by clicking it in "Your documents".

### Spreadsheet regression specs

The specs added for the spreadsheet regression plan (`number-formats-dates`,
`sorting-filtering`, `charts`, and the ones that follow) do not use the create-new route.
Each test gets its own blank workbook from the `ownFile` fixture (see "Every
test works on its own file" below): `await ownFile.open('xlsx')` uploads it under
a name built from the test title, opens it, and deletes it after the test. Import
`test` and `expect` from `frontend/tests/own-file`, not from `@playwright/test`,
to get the fixture. Cell values are read from the editor's model with
`readCell` / `expectCell`, which also give the number format and the computed
value of a formula.

The folder `frontend/helpers/spreadsheet/` is not the same as
`frontend/tests/helpers.ts`: the first holds what only these specs need, and it
imports the second for the shared editor and storage helpers. Existing specs keep
their own ways of reading cells and can move to `readCell` later.

If a test's report carries a `warning` note saying the editor was reloaded, the
editing surface was covered (probably by the layout splitter) while the editor opened and
`waitForEditorReady` reloaded the tab (see `tests/helpers.ts`). The test still
ran; the note only records that the glitch happened. We could not reproduce it
outside the suite (240 plain opens of a blank spreadsheet never showed it), so
no issue is filed yet. If you see the note often, please capture the element that
covers the surface and report it. A note about "chart gallery data" means the
editor briefly lacked the function that builds the chart gallery (web-apps#560)
and `insertChart` waited for it; the test went on normally, or failed with the
editor's dialog text if the function never appeared.

### Fixtures

The `open-*` specs upload a file from `frontend/fixtures/` and check the editor
shows exactly what is in it. Each fixture is the smallest valid file of its
type holding one known string. `make-fixtures.py` writes them from raw XML, and
the PDF from raw PDF syntax, rather than saving them out of an editor, so a
fault in our own writer cannot bake itself into the oracle. The strings live in
`FIXTURE_TEXT` in both that script and `tests/helpers.ts`; change one, change
the other, then rebuild:

```sh
python3 -I frontend/fixtures/make-fixtures.py
```

`uploadFixtureFile` checks each fixture holds its `FIXTURE_TEXT` string before
uploading it, so drifted strings or a fixture left unrebuilt fail as that,
rather than as an editor content mismatch. The OOXML packages are stored
uncompressed and the PDF content stream is left uncompressed, to keep that
check a plain byte search; they are a few KB either way.

### Every test works on its own file

Each test uploads its own blank document, opens only that file, and deletes it
when the test ends, pass or fail. The `ownFile` fixture in
`frontend/tests/own-file.ts` does this, and names the file after the test
(`testFileName`), for example `an-edit-survives-closing-and-reopening-1a2b3c4d.docx`.

Why:

- The create-new route hands out the lowest free name (`new (N).ext`), so two
  parallel workers, or a test and a leftover from an earlier run, could open or
  delete each other's file. Own names make that impossible.
- A failing test is easy to trace: the file name says which test made it.
- Nothing piles up on a long-lived server (`E2E_BASE_URL`), because cleanup runs
  even when the test fails.
- Tests that must use the create-new route (it is what they test) hand the
  app-named file to `ownFile.track()`. Those are deleted once per worker, not
  per test, because a freed name goes straight to the next create-new while
  docservice may still be writing the first file.

The blank document is not stored in this repo. `uploadBlankFile` fetches the
template the example app's create-new route uses
(`/example/assets/document-templates/new/en-US/new.<ext>`, from the
`document-templates` submodule) from the server under test and uploads it under
the test's own name. A test therefore starts from what a user sees after "Create
new", and it cannot drift from the image being tested.

The file store is server-side and shared by every spec (it is keyed by client
IP) while spec files run in parallel workers, so a spec may only assert on rows
it created itself, never on the list as a whole. `ownFile` deletes each test's
files when the test ends, and cleanup waits for a file to stop changing before
removing it, which matters when running against a long-lived server via
`E2E_BASE_URL`.

## Prerequisites

| Requirement | Version / note                                              |
| ----------- | ----------------------------------------------------------- |
| Node.js     | `^22.13` or `>=24` (`@axe-core/playwright` needs `>=22.12`) |
| npm         | Bundled with Node.js                                        |
| Docker      | Required unless `E2E_BASE_URL` points to an existing server |

## Installation

All commands are run from the `e2e/` directory.

```sh
npm ci                          # install exact versions from package-lock.json
npx playwright install chromium # download the browser binary
```

Use `npm install` instead of `npm ci` only when you intend to change dependencies.

## Running the tests

```sh
npm test                 # all tests, headless
npm run test:headed      # all tests, visible browser
```

Run a subset by passing Playwright CLI arguments after `--`:

```sh
npm test -- tests/pdf-form                   # all specs in one folder
npm test -- tests/document/document-editing.spec.ts   # a single spec file
npm test -- -g "<test title>"                # tests matching a title
npm test -- --debug                          # Playwright Inspector, step through
npm test -- --ui                             # interactive UI mode
npm test -- --retries=0 --workers=1          # override config for a local run
```

### Against an existing server

Set `E2E_BASE_URL` to skip Docker entirely, for example against the dev server started from `develop/` (see the root [`AGENTS.md`](../AGENTS.md)). The server needs `EXAMPLE_ENABLED=true`, as the tests drive `/example/`.

```sh
E2E_BASE_URL=http://localhost:8080 npm test                     # bash / Git Bash
```

```powershell
$env:E2E_BASE_URL = 'http://localhost:8080'; npm test           # PowerShell
```

### Against a specific image

```sh
E2E_IMAGE=ghcr.io/euro-office/documentserver:dev E2E_HOST_PORT=9000 npm test
```

### Server logs

When the tests start the container themselves, teardown copies its logs into `e2e/server-logs/` before removing it: `container.log` (`docker logs`) plus the contents of `/var/log/euro-office/documentserver` (docservice, converter, nginx, example app). When a test times out waiting for an editor, these show whether the server was slow (conversions queued) or broken (errors). The folder is cleared at the start of each save, so it only holds the last run, and it is gitignored.

In CI it is uploaded as its own artifact, `server-logs-<sha>`, next to `playwright-report-<sha>`. Nothing is saved when you run against your own server with `E2E_BASE_URL`, because the tests do not own that container.

## Test tags

Every test carries tags, so a subset can be selected with `--grep` instead of by file path. Tags are set with Playwright's `tag` option, usually on the `test.describe` (its tests inherit them):

```ts
test.describe('Document - create new document', { tag: ['@document', '@smoke', '@regression'] }, () => {
```

| Tag                                                            | Meaning                                                      |
| -------------------------------------------------------------- | ------------------------------------------------------------ |
| `@document`, `@spreadsheet`, `@presentation`, `@pdf`, `@visio` | Area: the editor the test exercises. Exactly one per test.   |
| `@mobile`                                                      | Extra tag on the mobile-editor tests, next to their area tag |
| `@known-bug`                                                   | Extra tag on a test that covers an open bug, see below       |
| `@smoke`                                                       | The fast sanity set, see below                               |
| `@regression`                                                  | The full suite, see below                                    |
| `@a11y`                                                        | Accessibility scans, excluded unless asked for, see below    |
| `@ignore`                                                      | Temporarily excluded from every run, see below               |

### Rules

- Every test has exactly one area tag and `@regression` (the `@a11y` scans carry `@a11y` instead of `@regression`). Tests that also qualify for the smoke set add `@smoke`.
- Tag every new test when you write it. Keep to the area names above: do not introduce a second spelling such as `@sheet` or `@pdf-form`.

**`@smoke`** is the set that runs on every pull request and every build of `main`, including the nightly build, except for release preparation pull requests (`release/*`), which run the whole suite. The suite will keep growing, and running all of it on every PR would make CI slow, so smoke holds one test for each core user action of each editor. If one of them fails, the editor is broken for users, whatever else is wrong.

The smoke set today (30 tests):

| Area         | Smoke | Tests                                                                    |
| ------------ | ----- | ------------------------------------------------------------------------ |
| Document     | 6     | create, delete, edit, edit and reopen, open, save                        |
| Presentation | 7     | create, delete, edit, edit and reopen, open, save, build a deck (slides) |
| PDF form     | 6     | create, delete, edit, edit and reopen, open, save                        |
| Spreadsheet  | 6     | create, delete, edit, edit and reopen, open, save                        |
| Mobile       | 3     | one load check per editor                                                |
| Visio        | 2     | open a `.vsdx` on desktop, open a `.vsdx` on mobile                      |

The logic behind the selection:

- Every editor gets the same core actions (document differs only in the delete test, see below), so a gap in one editor shows up at once: **create** (the create-new route), **open** an existing file, **edit** it, **save** it and **reopen** to see the edit survived, and **delete** it. Presentation, PDF form and spreadsheet use the shared delete test, which deletes an uploaded file from the file list. Document's smoke delete test is a different scenario, "deleting one document leaves the others in place", which deletes one of two files and checks the other stays (the shared test also runs for document, as `@regression` only).
- One test per action and editor. Variants (other formats, other content, error paths) stay `@regression` only. For example, "Save Copy As" tests are not smoke.
- Mobile only checks that each editor loads.
- Visio is view-only and has no create-new template, so its two tests only open an uploaded file. They were smoke before this selection and are kept as they were.
- Presentation also has "build a deck of 3 slides", because adding slides is the core action of that editor.

Rules for adding to it:

- Add a smoke test only for a core action that no smoke test of that editor covers yet, and update the table above in the same change.
- A smoke test must be stable (no known flakiness) and reasonably short. Check with `--repeat-each=10` before tagging.
- New feature tests, edge cases and bug regressions are `@regression` only.
- Run it on every build, image or deploy.

**`@regression`** is the full suite, which checks that existing behaviour has not broken. It includes every test, smoke tests too. Run it before a release (the release workflow runs all of it) and after larger changes. Pull request and main CI runs only `@smoke`, except on `release/*` pull requests, which are the last check before a tag and run everything. `ci.yml` passes `grep: '@smoke'` to `e2e.yml` unless the PR's head branch starts with `release/`; an empty `grep` means "all tests", and `head_ref` is empty on pushes to `main`, so `main` stays on smoke.

> **The nightly gate is smoke only.** The nightly build is the `chore/nightly-submodule-bump` pull request into `main`. It runs the same e2e job as every other PR, so `:nightly` and `:latest-dev` are published once the 30 smoke tests (and the upgrade check) pass. The full `@regression` suite does not gate them. It runs only on a release tag, in `release.yml`, and that run starts after the images are published, so a failure there does not stop the release. To change this, pass an empty `grep` to `e2e.yml` for the nightly build in `ci.yml`.

**`@known-bug`** marks a test that covers a bug that is already reported. Write it with `test.fail()` and the issue in an `issue` annotation, so it passes while the bug exists and fails with "expected to fail, but passed" once the bug is fixed, which is the sign to check the issue and remove the test's `test.fail()`. Known-bug tests run like any other, so a fix shows up as a failing check on the next pull request, and whoever sees it removes the `test.fail()` and the `@known-bug` tag from that test. Add `@ignore` as well only when the test should not run at all, for example while it is still undecided whether the behaviour is a bug.

**`@a11y`** marks the axe accessibility scans in `accessibility.spec.ts`. They only attach a violation summary per editor to the Playwright report and assert nothing yet, so `playwright.config.ts` skips them by default (`grepInvert`), in CI too. Set `E2E_A11Y=1` to run them. They will join `@regression` once per-editor baselines and assertions land.

**`@ignore`** marks a test that is temporarily excluded from every run, local and CI, for example because it is flaky or obsolete and waiting for a fix or removal.

- Add it next to the test's other tags, which stay in place so the test is easy to restore, and put a comment above it with the reason and a Jira key, for example `// flaky on slow CI, see EUOFFICE-xxx`.
- It is a temporary state: fix the test or delete it.
- `playwright.config.ts` skips these tests by default (`grepInvert`). Set `E2E_INCLUDE_IGNORED=1` to run them, for example to check whether a flaky test is fixed.

### Selecting tests by tag

A combined pattern is matched against the tags in the order they are written on the test, which is area first, then `@smoke`, then `@regression`.

```sh
npm test -- --grep @smoke                  # quick sanity check
npm test -- --grep "@document.*@smoke"     # smoke tests for one area (area tag first)
npm test -- --grep @spreadsheet            # one area
npm test -- --grep-invert @mobile          # everything except the mobile tests
npm test -- --list --grep @smoke           # list what would run, without running it
```

```sh
E2E_INCLUDE_IGNORED=1 npm test -- --grep @ignore   # run only the ignored tests
E2E_A11Y=1 npm test -- --grep @a11y                # run only the accessibility scans
```

## Code quality

Formatting is enforced by Prettier, linting by ESLint and types by `tsc`. Run the checks before every commit:

```sh
npm run check    # report only; modifies nothing
npm run fix      # format, lint with auto-fix, type-check
```

The rules live in [`eslint.config.mjs`](eslint.config.mjs), [`.prettierrc.json`](.prettierrc.json) and [`.editorconfig`](.editorconfig). `tsc` cannot auto-fix, so type errors always need a manual fix.
