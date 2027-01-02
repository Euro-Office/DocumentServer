/**
 * SPDX-FileCopyrightText: 2026 Euro-Office contributors
 * SPDX-License-Identifier: AGPL-3.0-only
 */

/**
 * Vite dev server for Euro-Office frontend development (lives in the
 * DocumentServer repo, not in the web-apps submodule, so it is not subject to
 * the submodule bump automation).
 *
 * Replaces the slow "make web-apps-dev → webpack → test" loop: Vite serves the
 * unbundled frontend straight from the working tree (the committed dev loaders
 * web-apps/apps/<editor>/<sub>/index.html + app_dev.js, LESS compiled in the
 * browser, sdkjs loaded from source via sdkjs/develop/sdkjs/<module>/scripts.js)
 * and proxies every backend call to a running DocumentServer.
 *
 * URL layout mirrors the production nginx config
 * (document-server-package/common/documentserver/nginx/includes/ds-docservice.conf.m4):
 *
 *   served from this checkout (root = repository root):
 *     /web-apps/...            web-apps/            (sources; dev HTML loaders)
 *     /sdkjs/...               sdkjs/               (sources via scripts.js lists)
 *     /fonts/...               core-fonts/
 *     /dictionaries/...        dictionaries/
 *     /web-apps/vendor/...     web-apps/vendor/ if committed, else
 *                              web-apps/build/node_modules/ (the vendor dirs are
 *                              empty in a fresh checkout; the libs are declared
 *                              in web-apps/build/package.json and mapped in
 *                              web-apps/build/vendor.manifest.mjs — run
 *                              `npm ci` there once, same as for make web-apps).
 *                              If that is missing too, the request falls through
 *                              to the backend, which serves the deployed vendor
 *                              files.
 *     /document_editor_service_worker.js  sdkjs/common/serviceworker/…
 *     /meta/formats            document-formats/onlyoffice-docs-formats.json
 *
 *   proxied to the DocumentServer (VITE_BACKEND, default http://localhost:80):
 *     everything else — /docservice, /example, /welcome, /healthcheck,
 *     /internal, /info, /converter, /ai-proxy, /cache/files, /sdkjs-assets,
 *     /sdkjs-plugins, and any frontend-path file that does not exist on disk
 *     (built artifacts such as sdkjs/word/sdk-all-min.js or
 *     sdkjs/common/AllFonts.js, which the installed server provides).
 *     The original Host header is forwarded unchanged so the server builds
 *     absolute URLs (presigned /cache/files downloads, editor iframe links)
 *     pointing back at this Vite origin — they stay same-origin in the browser
 *     and are proxied too, instead of failing CORS against the backend port.
 *     WebSocket upgrades (the socket.io /doc/… channel) are tunnelled to the
 *     backend the same way; without that the editor dies with
 *     "Download failed. Press Ok to close the editor."
 *
 *   a leading version prefix (/9.2.1-…/…) is stripped for the checkout
 *   lookup, matching the versioned `location` blocks in
 *   ds-docservice.conf.m4. Requests that fall through to the backend keep
 *   their ORIGINAL url: nginx serves versioned URLs directly but
 *   302-redirects unversioned ones to the versioned URL, so proxying the
 *   stripped URL would bounce the browser between this server and the
 *   backend forever (ERR_TOO_MANY_REDIRECTS).
 *
 * Usage:
 *   cd develop/vite && npm install         # once (vite only; vendor libs come
 *                                           # from web-apps/build — `npm ci` there)
 *   npm run dev                             # http://localhost:5173
 *   VITE_BACKEND=http://localhost:8080 npm run dev   # eo.sh instance on another port
 *   # open an editor, e.g.:
 *   #   http://localhost:5173/web-apps/apps/documenteditor/main/index.html
 *   # editors: documenteditor, spreadsheeteditor, presentationeditor,
 *   #          visioeditor, pdfeditor (+ /embed, /forms subpaths)
 */

import { createReadStream, existsSync, statSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawnSync } from 'node:child_process';
import { defineConfig } from 'vite';
// Brand defines (normally webpack's DefinePlugin) — single source of truth in
// the web-apps submodule.
import { themeDefines } from '../../web-apps/build/theme.config.mjs';

const VITE_DIR = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(VITE_DIR, '..', '..');
const WEB_APPS = path.join(REPO_ROOT, 'web-apps');
const NODE_MODULES = path.join(VITE_DIR, 'node_modules');
const WEB_APPS_BUILD_NODE_MODULES = path.join(WEB_APPS, 'build', 'node_modules');
const SDKJS = path.join(REPO_ROOT, 'sdkjs');

const BACKEND = process.env.VITE_BACKEND || process.env.EO_BACKEND || 'http://localhost:80';
const PORT = Number(process.env.VITE_PORT || 5173);

// dest (under web-apps/) → src (under node_modules), from
// web-apps/build/vendor.manifest.mjs. Only the entries whose vendor/ copy is
// not committed to the repo are needed at runtime; keep in sync with
// vendor.manifest.mjs.
const VENDOR_FROM_NODE_MODULES = new Map([
    ['vendor/jquery/jquery.min.js', 'jquery/dist/jquery.min.js'],
    ['vendor/jquery/jquery.js', 'jquery/dist/jquery.js'],
    ['vendor/jquery/jquery.browser.min.js', 'jquery.browser/dist/jquery.browser.min.js'],
    ['vendor/socketio/socket.io.min.js', 'socket.io-client/dist/socket.io.min.js'],
    ['vendor/underscore/underscore-min.js', 'underscore/underscore-min.js'],
    ['vendor/underscore/underscore.js', 'underscore/underscore.js'],
    ['vendor/backbone/backbone.js', 'backbone/backbone.js'],
    ['vendor/requirejs/require.js', 'requirejs/require.js'],
    ['vendor/requirejs-text/text.js', 'requirejs-text/text.js'],
]);

const MIME_TYPES = {
    '.html': 'text/html; charset=utf-8',
    '.htm': 'text/html; charset=utf-8',
    '.js': 'text/javascript; charset=utf-8',
    '.mjs': 'text/javascript; charset=utf-8',
    '.cjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.less': 'text/plain; charset=utf-8', // compiled in the browser by less.js
    '.json': 'application/json; charset=utf-8',
    '.map': 'application/json; charset=utf-8',
    '.svg': 'image/svg+xml',
    '.png': 'image/png',
    '.jpg': 'image/jpeg',
    '.jpeg': 'image/jpeg',
    '.gif': 'image/gif',
    '.webp': 'image/webp',
    '.ico': 'image/x-icon',
    '.txt': 'text/plain; charset=utf-8',
    '.md': 'text/plain; charset=utf-8',
    '.xml': 'application/xml; charset=utf-8',
    '.pdf': 'application/pdf',
    '.ttf': 'font/ttf',
    '.otf': 'font/otf',
    '.woff': 'font/woff',
    '.woff2': 'font/woff2',
    '.eot': 'application/vnd.ms-fontobject',
    '.wasm': 'application/wasm',
    '.webmanifest': 'application/manifest+json',
};

function mimeType(file) {
    return MIME_TYPES[path.extname(file).toLowerCase()] || 'application/octet-stream';
}

/** Strip a leading /<version>[-…]/ prefix, mirroring nginx's versioned locations. */
function stripVersionPrefix(url) {
    return url.replace(/^\/\d+\.\d+\.\d+[\w.-]*(\/|$)/, '/');
}

// Both node_modules candidates live under REPO_ROOT, so a filesystem hit can be
// returned as a URL path directly (REPO_ROOT is the web root). web-apps/build
// is checked first: its package.json is the canonical, Renovate-maintained
// source for the vendor libs.
function firstExistingNodeModules(rel) {
    for (const nm of [WEB_APPS_BUILD_NODE_MODULES, NODE_MODULES]) {
        const p = path.join(nm, rel);
        if (existsSync(p)) return '/' + path.relative(REPO_ROOT, p).split(path.sep).join('/');
    }
    return null;
}

function resolveVendorFile(urlPath) {
    // urlPath starts with /web-apps/vendor/
    const rel = urlPath.replace(/^\/web-apps\//, '');
    if (existsSync(path.join(WEB_APPS, rel))) return null; // committed vendor copy wins
    const mapped = VENDOR_FROM_NODE_MODULES.get(rel);
    if (mapped) {
        const found = firstExistingNodeModules(mapped);
        if (found) return found;
    }
    // Generic fallbacks: vendor/<pkg>/<rest> → node_modules/<pkg>/<rest> or …/dist/<rest>
    // (covers e.g. vendor/less/dist/less.js → less/dist/less.js).
    const parts = rel.split('/');
    if (parts[0] === 'vendor' && parts.length > 2) {
        const pkg = parts[1];
        const rest = parts.slice(2).join('/');
        for (const cand of [path.join(pkg, rest), path.join(pkg, 'dist', rest)]) {
            const found = firstExistingNodeModules(cand);
            if (found) return found;
        }
    }
    return undefined; // not resolvable here → let the proxy fallback handle it
}

const SINGLE_FILE_MAP = new Map([
    ['/document_editor_service_worker.js', '/sdkjs/common/serviceworker/document_editor_service_worker.js'],
    ['/meta/formats', '/document-formats/onlyoffice-docs-formats.json'],
]);

/**
 * Generates sdkjs/develop/sdkjs/<module>/scripts.js (the file lists the dev HTML
 * loaders pull in) when missing. Cheap: no compilation, just config expansion.
 * glob (a dep of this package) is put on NODE_PATH for the sdkjs script.
 */
function ensureSdkDevelopScripts() {
    const missing = ['word', 'cell', 'slide', 'visio'].filter(
        (m) => !existsSync(path.join(SDKJS, 'develop', 'sdkjs', m, 'scripts.js')),
    );
    if (missing.length === 0 && process.env.SDK_DEV_REGEN !== '1') return;
    const res = spawnSync(process.execPath, [path.join(SDKJS, 'build', 'scripts', 'build-develop.cjs')], {
        cwd: path.join(SDKJS, 'build'),
        stdio: 'inherit',
        env: {
            ...process.env,
            SKIP_STANDALONE: '1',
            NODE_PATH: [NODE_MODULES, process.env.NODE_PATH || ''].filter(Boolean).join(path.delimiter),
        },
    });
    if (res.status !== 0) {
        console.warn('[vite] could not generate sdkjs/develop script lists. The editors will not boot until it succeeds.');
    }
}

/**
 * Serves an editor HTML page with the brand identifiers (normally provided by
 * webpack's DefinePlugin via themeDefines()) defined as page globals.
 */
async function injectBrandDefines(file, res) {
    let html = await readFile(file, 'utf8');
    const defines = Object.entries(themeDefines())
        .map(([k, v]) => `var ${k} = ${v};`)
        .join('\n');
    const snippet = `<script>\n${defines}\n</script>`;
    html = html.replace(/(<head[^>]*>)/i, `$1\n${snippet}`);
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
    res.end(html);
}

/**
 * Raw WebSocket upgrade tunnel to the backend. The editor's socket.io channel
 * (/doc/…/c/?EIO=4&transport=websocket) is a plain HTTP Upgrade, so pipe the
 * socket through to the DocumentServer. Vite's own HMR socket (sec-websocket-
 * protocol "vite-hmr"/"vite-ping") is left to Vite.
 */
function proxyUpgrade(req, socket, head) {
    const target = new URL(BACKEND);
    const headers = { ...req.headers }; // keep original Host (see proxyToBackend)
    const lines = [`${req.method} ${req.url} HTTP/${req.httpVersion}`];
    for (const [k, v] of Object.entries(headers)) lines.push(`${k}: ${v}`);
    const upstream = net.connect(Number(target.port) || 80, target.hostname, () => {
        upstream.write(lines.join('\r\n') + '\r\n\r\n');
        if (head && head.length) upstream.write(head);
        socket.pipe(upstream);
        upstream.pipe(socket);
    });
    upstream.on('error', () => socket.destroy());
    socket.on('error', () => upstream.destroy());
}

/** Minimal streaming reverse proxy on top of global fetch (no extra deps). */
function proxyToBackend(req, res) {
    const target = new URL(req.url, BACKEND);
    // Keep the ORIGINAL Host header (e.g. localhost:5173): the DocumentServer
    // builds absolute download/editor URLs from it, so they point back at this
    // Vite origin and stay same-origin in the browser (no CORS failure on the
    // presigned /cache/files downloads). nginx's secure_link signs $uri (path
    // only), so the signature stays valid through the proxy.
    const headers = { ...req.headers };
    delete headers['accept-encoding']; // get identity so we can stream bytes through
    delete headers['connection'];
    delete headers['content-length'];
    // fetch() silently drops the `host` header (forbidden per the Fetch spec) and
    // replaces it with the target's host, so the backend would see `localhost`
    // instead of `localhost:5173` and build absolute URLs (e.g. the example
    // app's /example/editor redirect) pointing at port 80. Pass the original
    // host via x-forwarded-host, which the example app prefers over host.
    if (req.headers.host) headers['x-forwarded-host'] = req.headers.host;
    headers['x-forwarded-proto'] = req.headers['x-forwarded-proto'] || 'http';

    const hasBody = !['GET', 'HEAD'].includes(req.method);
    fetch(target, {
        method: req.method,
        headers,
        body: hasBody ? req : undefined,
        duplex: 'half',
        redirect: 'manual',
    }).then(async (upstream) => {
        const out = {};
        upstream.headers.forEach((v, k) => {
            if (['content-encoding', 'content-length', 'transfer-encoding', 'connection'].includes(k)) return;
            out[k] = v;
        });
        const setCookies = upstream.headers.getSetCookie?.() ?? [];
        if (setCookies.length) out['set-cookie'] = setCookies;
        res.writeHead(upstream.status, out);
        if (upstream.body) {
            for await (const chunk of upstream.body) res.write(chunk);
        }
        res.end();
    }).catch((err) => {
        if (!res.headersSent) res.writeHead(502, { 'content-type': 'text/plain' });
        res.end(`vite proxy: backend ${BACKEND} unreachable: ${err.message}`);
    });
}

export default defineConfig({
    // The repository root is the web root: /web-apps, /sdkjs, /dictionaries, …
    // resolve exactly like they do under the installed DocumentServer.
    root: REPO_ROOT,
    appType: 'custom', // no SPA fallback — unmatched URLs go to the backend proxy
    publicDir: false,
    logLevel: 'info',
    optimizeDeps: { noDiscovery: true, include: [] },
    server: {
        port: PORT,
        strictPort: true,
        fs: { allow: [REPO_ROOT] },
        proxy: {}, // handled by middleware below (needs the exists-on-disk check)
    },
    plugins: [
        {
            name: 'eo-frontend-dev',
            configureServer(server) {
                ensureSdkDevelopScripts();

                // Runs BEFORE Vite's internal middlewares: rewrite aliased URLs,
                // then serve every file that exists in the checkout ourselves.
                // Serving directly (instead of via Vite's static/transform
                // middlewares) is deliberate: the frontend is AMD + classic
                // scripts + browser-compiled LESS, so files must reach the
                // browser verbatim — no ES-module transform, no .less compile,
                // no extensionless-file-as-JS guesses (.dic/.aff/COPYING_…).
                server.middlewares.use((req, res, next) => {
                    if (!req.url || req.url.startsWith('/@')) return next(); // Vite internals
                    const originalUrl = req.url;
                    const query = req.url.includes('?') ? '?' + req.url.split('?').slice(1).join('?') : '';
                    const url = stripVersionPrefix(req.url.split('?')[0]) + query;
                    req.url = url;

                    const pathOnly = url.split('?')[0];

                    const single = SINGLE_FILE_MAP.get(pathOnly);
                    if (single && existsSync(path.join(REPO_ROOT, single))) {
                        req.url = single + query;
                    } else if (pathOnly.startsWith('/fonts/')) {
                        const mapped = '/core-fonts/' + pathOnly.slice('/fonts/'.length);
                        if (existsSync(path.join(REPO_ROOT, mapped))) req.url = mapped + query;
                    } else if (pathOnly.startsWith('/web-apps/vendor/')) {
                        const mapped = resolveVendorFile(pathOnly);
                        if (mapped) req.url = mapped + query;
                        // null = committed vendor copy (serve as-is);
                        // undefined = unresolvable → backend proxy fallback
                    }

                    // Theme LESS stubs are generated by the webpack build
                    // (web-apps/build/theme.config.mjs applyThemeLessOverrides
                    // writes them into the source tree). In a fresh checkout
                    // they are missing — serve the equivalent redirector on
                    // the fly instead.
                    if (/_theme-(main|mobile-overrides)\.less$/.test(pathOnly)) {
                        const file = path.join(REPO_ROOT, pathOnly);
                        if (!existsSync(file)) {
                            const theme = process.env.THEME || 'euro-office';
                            const themeLess = path.join(WEB_APPS, 'theme', theme, 'assets', 'less');
                            const target = pathOnly.endsWith('_theme-main.less')
                                ? path.join(themeLess, 'theme.less')
                                : path.join(themeLess, 'overrides', 'mobile-overrides.less');
                            const rel = path.relative(path.dirname(file), target).replace(/\\/g, '/');
                            res.writeHead(200, { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store' });
                            res.end(`@import "${rel}";\n`);
                            return;
                        }
                    }

                    const file = path.join(REPO_ROOT, req.url.split('?')[0]);
                    if (existsSync(file) && statSync(file).isFile()) {
                        if (file.endsWith('.html') && file.includes(`${path.sep}web-apps${path.sep}apps${path.sep}`)) {
                            // The webpack build defines the brand identifiers via
                            // DefinePlugin (themeDefines()); raw sources reference
                            // them as bare globals, so define them in the page.
                            injectBrandDefines(file, res);
                            return;
                        }
                        res.writeHead(200, {
                            'content-type': mimeType(file),
                            'cache-control': 'no-store',
                        });
                        createReadStream(file).pipe(res);
                        return;
                    }
                    // Not a file in the checkout → belongs to the backend.
                    // Restore the original (possibly version-prefixed) URL:
                    // nginx serves versioned URLs directly but 302-redirects
                    // unversioned ones to the versioned URL, so proxying the
                    // stripped URL would send the browser into a redirect
                    // loop between this server and the backend.
                    req.url = originalUrl;
                    next();
                });

                // Returned function = runs AFTER Vite's internal middlewares and
                // once the HTTP server exists: whatever is left was not a file
                // in the checkout → it belongs to the backend.
                return () => {
                    server.middlewares.use((req, res) => {
                        console.log(`[vite] proxy ${req.method} ${req.url} → ${BACKEND}`);
                        proxyToBackend(req, res);
                    });

                    // WebSocket upgrades (socket.io /doc/… channel) → backend.
                    server.httpServer?.on('upgrade', (req, socket, head) => {
                        const proto = req.headers['sec-websocket-protocol'] || '';
                        if (proto.includes('vite')) return; // Vite HMR/ping socket
                        console.log(`[vite] ws upgrade ${req.url} → ${BACKEND}`);
                        proxyUpgrade(req, socket, head);
                    });
                };
            },
        },
    ],
});
