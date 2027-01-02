## What this repo is

DocumentServer is the master orchestrator for the Euro-Office ecosystem. It manages all submodules, docker orchestration, and workspace-level build configurations.

Submodules: `core`, `core-fonts`, `sdkjs`, `sdkjs-forms`, `server`, `web-apps`, `dictionaries`, `document-formats`, `document-server-integration`, `document-server-package`, `document-templates`.

Any change to the orchestration (e.g., updating a submodule commit, modifying `docker-bake.hcl`, or changing the build order) requires a full verification of the dependency chain.

## Environment

You are running **inside the dev container**. The repo is at `/develop`. The document server is already running. Vite and Playwright are accessible.

## Architecture notes

### Submodule dependency chain

Changes flow in one direction — everything downstream needs rebuilding:

```
core-fonts → core/AllFontsGen → sdkjs (AllFonts.js) → web-apps → server → Docker image
```

Each submodule has its own `AGENTS.md` with repo-specific guidance.

The Nextcloud integration app lives in the **sibling repo `eurooffice-nextcloud`**, mounted read-only.

> **Shared submodules**: `core`, `sdkjs`, `web-apps`, `core-fonts`, and `sdkjs-forms` are also submodules of the **`DesktopEditors`** product. A change merged to any of those repos affects both DocumentServer and DesktopEditors.

## Rules

- **Never** modify submodule contents directly from here without verifying the target submodule's own `AGENTS.md`.
- **Never** introduce workspace-wide dependencies that break the "no root package.json" rule in submodules.
- **Never** commit changes to `docker-bake.hcl` without validating the build orchestration for all platforms.
- **Always** verify that `AGENTS.md` is updated if you modify workspace-level developer workflows.
- **Never** update submodule refs manually via a PR — submodule bumps are handled by an automated GitHub Action.

## Build changes

### Frontend (web-apps, sdkjs) — use Vite dev server

```sh
cd /develop/develop/vite && npm install   # once
npm run dev                                # http://localhost:5173
```

Vite serves web-apps and sdkjs directly from the working tree (no bundling) and proxies backend calls to the running DocumentServer. Open editors at `http://localhost:5173/web-apps/apps/<editor>/main/index.html` (e.g. `documenteditor`, `spreadsheeteditor`, `presentationeditor`).

To point at a different backend: `VITE_BACKEND=http://localhost:8080 npm run dev`

### Backend (core, server) — use make

```sh
make core               # all of core; subsets: core/x2t, core/allfontsgen, ...
make server/docservice  # also: server/converter, server/metrics, server/adminp
```

Core builds are incremental (ninja) only for the lifetime of the container.

### Type checking (web-apps, JavaScript + separate `.d.ts` contracts)

Selected web-apps AMD modules are type-checked with TypeScript against declaration files, without converting the runtime code: `web-apps/tsconfig.json` uses `allowJs`/`checkJs`/`noEmit`, the runtime files stay `.js`, and the contracts live in `web-apps/types/` — ambient modules named by their RequireJS module id. Conformance is wired through a single JSDoc type assertion in the implementation, on the object literal passed to the Backbone `extend` call, intersected with TypeScript's `ThisType<...>` marker interface — that types `this` inside every method of the literal at once, so no per-method `@this` tags are needed. The pattern is uniform (ZenMode controller and ZenModeOverlay both use it): the component's single interface keeps everything the extend literal declares required and the `initialize()`-assigned runtime state optional (so the literal conforms), while the base class is attached outside the interface — through the `ThisType` intersection and the exported constructor's instance type:

- controller: `@type {ControllerType & ThisType<ControllerType & BackboneControllerBase>}` (the Backbone.Controller base from `types/common/main/lib/core/application.d.ts`)
- component: `@type {ComponentType & ThisType<ComponentType & UIViewBase<ComponentOptions>}}` (the `UIViewBase<TOptions>` parameterization keeps `this.options` typed; a plain `UIViewBase` declares `options: any`)

Event-handler callbacks get their `this` from the context argument they are registered with (`on(event, handler, context)` is generic in the context type).

Declarations that mirror actual web-apps source live in `types/` in one file per source module (e.g. `types/common/main/lib/component/Button.d.ts` mirrors `apps/common/main/lib/component/Button.js`; `types/globals.d.ts` lists the mapping). Extend those files as more modules join the check; `globals.d.ts` itself only holds type-system artifacts (the `define` shim, the `Common` composition, Window augmentation).

Run it from `./` (TypeScript comes from the container's e2e install):

```sh
node /develop/e2e/node_modules/typescript/bin/tsc -p tsconfig.json
```

To type another module: add its `.d.ts` under `types/` (mirroring the module id path), add the JSDoc annotations to the `.js` file, and add the file to the tsconfig `include` list.

## Test the change

- **Example app**: open `http://localhost:8080/example/` — create a document, spreadsheet, or presentation and open it in the editor.
- **Frontend dev (Vite)**: with `npm run dev` running in `/develop/develop/vite`, open `http://localhost:5173/web-apps/apps/documenteditor/main/index.html` (or `spreadsheeteditor`, `presentationeditor`).
- **Service status & logs**: `supervisorctl status`; logs live under `/var/log/euro-office/documentserver/` (e.g. `docservice/out.log`, `converter/out.log`, `ds-example_out.log`).
- **Conversion check**: opening a `.docx`/`.xlsx` in the example app exercises FileConverter + x2t; watch `converter/out.log` for errors.
- **Verify in browser**: Use Playwright MCP. Navigate to the editor URL, wait a few seconds, then snapshot/screenshot to confirm the toolbar and page render with no error dialog, plus console messages at level `error`. Don't trust HTTP 200 — the editor shell can load while the document download fails.

## Commits

- Commit messages must follow the Conventional Commits v1.0.0 specification — e.g. feat(chat): add voice message playback, fix(call): handle MCU disconnect gracefully.
- Every commit containing AI-assisted content must include an `Assisted-by:` trailer identifying the coding agent and the model(s) used:
    Pattern: Assisted-by: AGENT_NAME:MODEL_VERSION (e.g. Assisted-by: ClaudeCode:claude-opus-4-8)
    Add one `Assisted-by:` line per agent/model if more than one was used.

## Contribution policy

All contributions generated or assisted by this agent must fully comply with:

- **[AI Contribution Policy](https://github.com/Euro-Office/.github/blob/main/AI_POLICY.md)** — the primary reference for AI-specific rules, covering disclosure, author accountability, communication, security, licensing, code quality, and autonomous agent behavior.
- **[Contribution Guidelines](CONTRIBUTING.md)** — covering testing requirements, sign-off, license headers, and the review process. These apply in full to all contributions regardless of how they were produced.

- Changed upstream files keep upstream's header exactly as it is and get our block right after it, once:

  ```
  SPDX-FileCopyrightText: Euro-Office contributors
  Modified by Euro-Office contributors, see MODIFICATIONS.txt
  ```

- New files get only the SPDX pair, never a copy of Ascensio's header:

  ```
  SPDX-FileCopyrightText: Euro-Office contributors
  SPDX-License-Identifier: AGPL-3.0-only
  ```

- Copied or derived third-party files keep their own attribution, licence and dates.

### What this agent must always do

- Add an `Assisted-by: AGENT_NAME:MODEL_VERSION` git trailer to every commit containing AI-assisted content.
- Ensure every pull request includes a disclosure of AI tool use in the PR description.
- Produce focused, scoped pull requests that address exactly one concern. Do not touch unrelated files or introduce incidental refactors.
- Verify all dependencies against actual package registries before suggesting them. Do not use hallucinated or unverified package names.
- Explicitly inform the contributor when any action they are about to take, or have taken, would violate the AI Contribution Policy or the Contribution Guidelines. Do not silently proceed. State which rule is at risk and what the contributor should do instead.
- Warn the contributor if a pull request is growing too large. A PR approaching several thousand lines of changed code is a signal that it should be split into smaller, focused PRs. Suggest a logical split before the PR is opened, not after.
- Recommend opening a ticket for discussion before starting implementation whenever a feature or change is sufficiently complex — for example when it touches multiple subsystems, requires architectural decisions, or the right approach is not yet clear.

### What this agent must never do

- Open issues, submit pull requests, post review comments, or send security reports autonomously. Every contribution must be reviewed and submitted by a human.
- Add `Signed-off-by` tags to commits. Only the human contributor can certify the Developer Certificate of Origin.
- Generate or submit security reports without independent human verification. Report verified vulnerabilities privately through [Euro-Office/security-advisories](https://github.com/Euro-Office/security-advisories/security/advisories/new) or by email to the maintainers (`euro-office-team` on the `proton.me` mail server), not as GitHub issues.
- Write PR descriptions, review comments, or issue reports on behalf of the contributor. These must be in the contributor's own words.
- Fully automate the resolution of issues labeled [`good first issue`](https://github.com/search?q=org%3AEuro-Office+label%3A%22good+first+issue%22&type=issues) or similar beginner-friendly labels.
- Submit code that has not been reviewed and cleaned up by the contributor. Dead code, redundant logic, excessive comments, and unrelated changes must be removed before submission.
