# Changelog

## v9.3.10

### Bug fixes

* server: docservice: authorize the open download only for the url the opening token signed by chrip in [server#112](https://github.com/Euro-Office/server/pull/112)
* server: docservice: reconnect and Document Builder token fixes for 9.3.10 by chrip in [server#137](https://github.com/Euro-Office/server/pull/137)
* server: start when default.json predates newer config keys by juliusknorr in [server#141](https://github.com/Euro-Office/server/pull/141)
* web-apps: l10n: sync translations from main to stable-9.3 by juliusknorr in [web-apps#561](https://github.com/Euro-Office/web-apps/pull/561)
* sdkjs: cell: load a spreadsheet's custom functions only after its macros were allowed by chrip in [sdkjs#402](https://github.com/Euro-Office/sdkjs/pull/402)
* core: doctrenderer: check script paths against the job folder on a server by chrip in [core#621](https://github.com/Euro-Office/core/pull/621)
* core: xmlsec: keep generated certificate serials readable and leave the serial alone in GetNumber by backportbot[bot] in [core#623](https://github.com/Euro-Office/core/pull/623)
* core: svg: draw pictures made only of `<use>` elements at a valid size by chrip in [core#627](https://github.com/Euro-Office/core/pull/627)
* core: font subsetting for PDF output and Document Builder checks for 9.3.10 by chrip in [core#628](https://github.com/Euro-Office/core/pull/628)
* document-server-package: packaging: keep root off the files of the ds account, for 9.3.10 by chrip in [document-server-package#52](https://github.com/Euro-Office/document-server-package/pull/52)

### Other changes

* DocumentServer: ci: take Linux runners from the runner tier variables by juliusknorr in [DocumentServer#693](https://github.com/Euro-Office/DocumentServer/pull/693)
* DocumentServer: build(docker): retry the apt steps when a mirror server lags behind by backportbot[bot] in [DocumentServer#691](https://github.com/Euro-Office/DocumentServer/pull/691)
* server: build(docker): retry the apt steps and DocService's npm install by DmySyz in [server#135](https://github.com/Euro-Office/server/pull/135)
* server: ci(e2e): find the install folder by its exact path by DmySyz in [server#138](https://github.com/Euro-Office/server/pull/138)
* sdkjs: build(docker): retry the apt steps when a mirror server lags behind by backportbot[bot] in [sdkjs#403](https://github.com/Euro-Office/sdkjs/pull/403)
* core: build(docker): retry the apt steps when a mirror server lags behind by DmySyz in [core#624](https://github.com/Euro-Office/core/pull/624)
* document-server-integration: build(docker): retry the apt steps when a mirror server lags behind by backportbot[bot] in [document-server-integration#37](https://github.com/Euro-Office/document-server-integration/pull/37)

### Compare to v9.3.9

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/c384e055684b...46835e09179a>
* server: <https://github.com/Euro-Office/server/compare/9dacedcbf0e7...540928f66862>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/322de7741310...b5346953a641>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/6b7a31de1630...b1c27ea57005>
* core: <https://github.com/Euro-Office/core/compare/9bb7005e7832...890992c74a24>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/9261399c935f...558d2fa9fc69>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/a8c17f495b03...45d45807c7c9>

## v9.3.9

### Features

* core: 3rdparty: fetch Sparkle and WinSparkle for the desktop updater by backportbot[bot] in [core#522](https://github.com/Euro-Office/core/pull/522)

### Bug fixes

* DocumentServer: docker: ship licence and notice files in the docs image by backportbot[bot] in [DocumentServer#631](https://github.com/Euro-Office/DocumentServer/pull/631)
* DocumentServer: docker: start with empty bind mounts and use branded paths (#578) by backportbot[bot] in [DocumentServer#634](https://github.com/Euro-Office/DocumentServer/pull/634)
* DocumentServer: docker: hand secrets to jq, sed and htpasswd outside their arguments (#575) by backportbot[bot] in [DocumentServer#635](https://github.com/Euro-Office/DocumentServer/pull/635)
* DocumentServer: ci: read all tags in is-latest.sh before deciding on a prerelease by backportbot[bot] in [DocumentServer#661](https://github.com/Euro-Office/DocumentServer/pull/661)
* server: wopi: support SharePoint SE (Authorization header, editnew for templates) by backportbot[bot] in [server#91](https://github.com/Euro-Office/server/pull/91)
* server: harden conversion requests, saved-file downloads, converter environment and direct requests by backportbot[bot] in [server#104](https://github.com/Euro-Office/server/pull/104)
* server: docservice: token and Document Builder fixes for 9.3.9 by chrip in [server#131](https://github.com/Euro-Office/server/pull/131)
* web-apps: mobile: don't add the safe area below the toolbar when embedding (sse, pe, ve) (#339) by backportbot[bot] in [web-apps#497](https://github.com/Euro-Office/web-apps/pull/497)
* web-apps: build: keep same-named sources in the embed bundles by backportbot[bot] in [web-apps#498](https://github.com/Euro-Office/web-apps/pull/498)
* web-apps: build: generate sprites before deploy-common copies them by backportbot[bot] in [web-apps#495](https://github.com/Euro-Office/web-apps/pull/495)
* web-apps: background-only-plugins: create missing toolbar button by backportbot[bot] in [web-apps#496](https://github.com/Euro-Office/web-apps/pull/496)
* web-apps: l10n: same German word for ignoring a spelling (#412) by backportbot[bot] in [web-apps#499](https://github.com/Euro-Office/web-apps/pull/499)
* web-apps: l10n: add Danish watermark texts (#400) by backportbot[bot] in [web-apps#500](https://github.com/Euro-Office/web-apps/pull/500)
* web-apps: show document strings as text in dialogs and link warnings by chrip in [web-apps#542](https://github.com/Euro-Office/web-apps/pull/542)
* sdkjs: cell: keep the sheet header and footer when printing with json params by backportbot[bot] in [sdkjs#287](https://github.com/Euro-Office/sdkjs/pull/287)
* sdkjs: cell: keep each sheet's fit to page when printing with json params by backportbot[bot] in [sdkjs#292](https://github.com/Euro-Office/sdkjs/pull/292)
* sdkjs: cell: 🐛 make pasting a tall vertical merge linear in its height by backportbot[bot] in [sdkjs#293](https://github.com/Euro-Office/sdkjs/pull/293)
* sdkjs: pdf: image stamps no longer crash when they are added (#216) by backportbot[bot] in [sdkjs#295](https://github.com/Euro-Office/sdkjs/pull/295)
* sdkjs: pdf: name the trigger types the builder API's field actions use by backportbot[bot] in [sdkjs#296](https://github.com/Euro-Office/sdkjs/pull/296)
* sdkjs: cell: stop CELL("protect") from compiling the cell style (#189) by backportbot[bot] in [sdkjs#305](https://github.com/Euro-Office/sdkjs/pull/305)
* sdkjs: word: a paragraph border no longer spreads to the empty lines around it (#217) by backportbot[bot] in [sdkjs#299](https://github.com/Euro-Office/sdkjs/pull/299)
* sdkjs: word: start a table on a new page when its first cell breaks before (#283) by backportbot[bot] in [sdkjs#298](https://github.com/Euro-Office/sdkjs/pull/298)
* sdkjs: word: do not count list bullets as words (#212) by backportbot[bot] in [sdkjs#300](https://github.com/Euro-Office/sdkjs/pull/300)
* sdkjs: cell: autofit all selected rows (#214) by backportbot[bot] in [sdkjs#301](https://github.com/Euro-Office/sdkjs/pull/301)
* sdkjs: word: add up paragraph spacing under doNotUseHTMLParagraphAutoSpacing (#191) by backportbot[bot] in [sdkjs#303](https://github.com/Euro-Office/sdkjs/pull/303)
* sdkjs: common: metric twins for Times, Courier and their aliases (#186) by backportbot[bot] in [sdkjs#304](https://github.com/Euro-Office/sdkjs/pull/304)
* sdkjs: word: no second page break after a section moved by footnotes (#251) by backportbot[bot] in [sdkjs#297](https://github.com/Euro-Office/sdkjs/pull/297)
* sdkjs: cell: stop CELL("prefix") from compiling the cell style (#249) by backportbot[bot] in [sdkjs#302](https://github.com/Euro-Office/sdkjs/pull/302)
* sdkjs: cell: open workbooks with rich value fallbacks, no TypeErrors on bad formula flags by backportbot[bot] in [sdkjs#294](https://github.com/Euro-Office/sdkjs/pull/294)
* sdkjs: pdf: run custom form scripts in an isolated worker by backportbot[bot] in [sdkjs#336](https://github.com/Euro-Office/sdkjs/pull/336)
* core: RtfFile: free the OLE buffer when objdata is empty by juliusknorr in [core#497](https://github.com/Euro-Office/core/pull/497)
* core: rtf: reserve room for the terminator in the lexer read buffer by backportbot[bot] in [core#490](https://github.com/Euro-Office/core/pull/490)
* core: rtf: Fix token parsing EOF and getc ungetc after EOF by backportbot[bot] in [core#491](https://github.com/Euro-Office/core/pull/491)
* core: docx-renderer: repeat odd-length dash arrays instead of reading past the end by backportbot[bot] in [core#492](https://github.com/Euro-Office/core/pull/492)
* core: PdfFile: free pCodes on DrawText early returns by backportbot[bot] in [core#493](https://github.com/Euro-Office/core/pull/493)
* core: odf: give columns without a style the default width in the xlsx import by backportbot[bot] in [core#494](https://github.com/Euro-Office/core/pull/494)
* core: scientific format matching and add regression tests by backportbot[bot] in [core#495](https://github.com/Euro-Office/core/pull/495)
* core: rtf: RTF shape border color mapping (#83) by backportbot[bot] in [core#498](https://github.com/Euro-Office/core/pull/498)
* core: docfile: bound FKP reads in the DOC binary parser by backportbot[bot] in [core#488](https://github.com/Euro-Office/core/pull/488)
* core: fontengine: don't read past the font thumbnail buffer by juliusknorr in [core#538](https://github.com/Euro-Office/core/pull/538)
* core: RtfFile: stop RTF form fields from aborting the import by juliusknorr in [core#540](https://github.com/Euro-Office/core/pull/540)
* core: PdfFile: keep glyph ids outside the font out of the subset by backportbot[bot] in [core#489](https://github.com/Euro-Office/core/pull/489)
* core: OOXML/Binary: validate the CSV import code page by juliusknorr in [core#541](https://github.com/Euro-Office/core/pull/541)
* core: OdfFile: keep empty styled cells and rows, and the cells next to merged ranges, in XLSX -> ODS by backportbot[bot] in [core#543](https://github.com/Euro-Office/core/pull/543)
* core: xmlsec: check PKCS#7 signatures against the signed data by backportbot[bot] in [core#566](https://github.com/Euro-Office/core/pull/566)
* core: x2t: stop XLSX -> XLS crashes on unresolved drawings and charts by juliusknorr in [core#539](https://github.com/Euro-Office/core/pull/539)
* core: TxtFile: clang-tidy cleanup and read-buffer leak fix by juliusknorr in [core#537](https://github.com/Euro-Office/core/pull/537)
* core: 3rdparty: verify the CEF download against the index checksum by backportbot[bot] in [core#575](https://github.com/Euro-Office/core/pull/575)
* document-server-integration: example: fetch callback links from the internal address by backportbot[bot] in [document-server-integration#25](https://github.com/Euro-Office/document-server-integration/pull/25)
* document-server-package: Pluginmanager script not installed due to rebranding by backportbot[bot] in [document-server-package#34](https://github.com/Euro-Office/document-server-package/pull/34)
* document-server-package: package: restore the Section 7(a) warranty term in debian/copyright by backportbot[bot] in [document-server-package#36](https://github.com/Euro-Office/document-server-package/pull/36)
* document-server-package: package: ship the plugin manager for every brand by backportbot[bot] in [document-server-package#35](https://github.com/Euro-Office/document-server-package/pull/35)
* document-server-package: scripts: restart docservice and converter by their supervisor names by backportbot[bot] in [document-server-package#49](https://github.com/Euro-Office/document-server-package/pull/49)
* document-server-package: packaging: checks in the scripts that root runs, for 9.3.9 by chrip in [document-server-package#50](https://github.com/Euro-Office/document-server-package/pull/50)

### Performance

* core: doctrenderer: convert texture metafiles once by backportbot[bot] in [core#496](https://github.com/Euro-Office/core/pull/496)
* document-server-package: nginx: compress responses to proxied requests by backportbot[bot] in [document-server-package#37](https://github.com/Euro-Office/document-server-package/pull/37)

### Other changes

* DocumentServer: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [DocumentServer#636](https://github.com/Euro-Office/DocumentServer/pull/636)
* DocumentServer: ci(release): move latest only for the highest stable tag by backportbot[bot] in [DocumentServer#642](https://github.com/Euro-Office/DocumentServer/pull/642)
* DocumentServer: chore(release): v9.3.9-rc.1 by eo-robot in [DocumentServer#657](https://github.com/Euro-Office/DocumentServer/pull/657)
* DocumentServer: chore(release): v9.3.9-rc.2 by eo-robot in [DocumentServer#662](https://github.com/Euro-Office/DocumentServer/pull/662)
* DocumentServer: test(e2e): backport the e2e suite from main without the Visio test by juliusknorr in [DocumentServer#682](https://github.com/Euro-Office/DocumentServer/pull/682)
* DocumentServer: build(docker): install util-linux and let ds update the converter fonts by backportbot[bot] in [DocumentServer#686](https://github.com/Euro-Office/DocumentServer/pull/686)
* web-apps: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [web-apps#501](https://github.com/Euro-Office/web-apps/pull/501)
* sdkjs: ci: run checks on PRs to stable-* branches (backport of #117) by juliusknorr in [sdkjs#306](https://github.com/Euro-Office/sdkjs/pull/306)
* sdkjs: ci(e2e): keep the owner of sdkjs when overlaying the nightly by backportbot[bot] in [sdkjs#379](https://github.com/Euro-Office/sdkjs/pull/379)
* core: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [core#499](https://github.com/Euro-Office/core/pull/499)
* core: ci: run E2E on the matching release image on stable branches by backportbot[bot] in [core#581](https://github.com/Euro-Office/core/pull/581)
* document-server-package: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [document-server-package#38](https://github.com/Euro-Office/document-server-package/pull/38)

### Compare to v9.3.8

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/8f3597157ce1...f62d6de53663>
* server: <https://github.com/Euro-Office/server/compare/2e7a2a131061...9dacedcbf0e7>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/f8d4506c130d...322de7741310>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/a1b8cac5d1bc...6b7a31de1630>
* core: <https://github.com/Euro-Office/core/compare/0c489c97a84c...9bb7005e7832>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/aedcb528d5f7...9261399c935f>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/7be57e6f967d...a8c17f495b03>

## v9.3.9-rc.2

### Bug fixes

* DocumentServer: ci: read all tags in is-latest.sh before deciding on a prerelease by backportbot[bot] in [DocumentServer#661](https://github.com/Euro-Office/DocumentServer/pull/661)

### Compare to v9.3.9-rc.1

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/6574175b516a...7d0156b23a33>

## v9.3.9-rc.1

### Features

* core: 3rdparty: fetch Sparkle and WinSparkle for the desktop updater by backportbot[bot] in [core#522](https://github.com/Euro-Office/core/pull/522)

### Bug fixes

* DocumentServer: docker: ship licence and notice files in the docs image by backportbot[bot] in [DocumentServer#631](https://github.com/Euro-Office/DocumentServer/pull/631)
* DocumentServer: docker: start with empty bind mounts and use branded paths (#578) by backportbot[bot] in [DocumentServer#634](https://github.com/Euro-Office/DocumentServer/pull/634)
* DocumentServer: docker: hand secrets to jq, sed and htpasswd outside their arguments (#575) by backportbot[bot] in [DocumentServer#635](https://github.com/Euro-Office/DocumentServer/pull/635)
* server: wopi: support SharePoint SE (Authorization header, editnew for templates) by backportbot[bot] in [server#91](https://github.com/Euro-Office/server/pull/91)
* server: harden conversion requests, saved-file downloads, converter environment and direct requests by backportbot[bot] in [server#104](https://github.com/Euro-Office/server/pull/104)
* web-apps: mobile: don't add the safe area below the toolbar when embedding (sse, pe, ve) (#339) by backportbot[bot] in [web-apps#497](https://github.com/Euro-Office/web-apps/pull/497)
* web-apps: build: keep same-named sources in the embed bundles by backportbot[bot] in [web-apps#498](https://github.com/Euro-Office/web-apps/pull/498)
* web-apps: build: generate sprites before deploy-common copies them by backportbot[bot] in [web-apps#495](https://github.com/Euro-Office/web-apps/pull/495)
* web-apps: background-only-plugins: create missing toolbar button by backportbot[bot] in [web-apps#496](https://github.com/Euro-Office/web-apps/pull/496)
* web-apps: l10n: same German word for ignoring a spelling (#412) by backportbot[bot] in [web-apps#499](https://github.com/Euro-Office/web-apps/pull/499)
* web-apps: l10n: add Danish watermark texts (#400) by backportbot[bot] in [web-apps#500](https://github.com/Euro-Office/web-apps/pull/500)
* web-apps: show document strings as text in dialogs and link warnings by chrip in [web-apps#542](https://github.com/Euro-Office/web-apps/pull/542)
* sdkjs: cell: keep the sheet header and footer when printing with json params by backportbot[bot] in [sdkjs#287](https://github.com/Euro-Office/sdkjs/pull/287)
* sdkjs: cell: keep each sheet's fit to page when printing with json params by backportbot[bot] in [sdkjs#292](https://github.com/Euro-Office/sdkjs/pull/292)
* sdkjs: cell: 🐛 make pasting a tall vertical merge linear in its height by backportbot[bot] in [sdkjs#293](https://github.com/Euro-Office/sdkjs/pull/293)
* sdkjs: pdf: image stamps no longer crash when they are added (#216) by backportbot[bot] in [sdkjs#295](https://github.com/Euro-Office/sdkjs/pull/295)
* sdkjs: pdf: name the trigger types the builder API's field actions use by backportbot[bot] in [sdkjs#296](https://github.com/Euro-Office/sdkjs/pull/296)
* sdkjs: cell: stop CELL("protect") from compiling the cell style (#189) by backportbot[bot] in [sdkjs#305](https://github.com/Euro-Office/sdkjs/pull/305)
* sdkjs: word: a paragraph border no longer spreads to the empty lines around it (#217) by backportbot[bot] in [sdkjs#299](https://github.com/Euro-Office/sdkjs/pull/299)
* sdkjs: word: start a table on a new page when its first cell breaks before (#283) by backportbot[bot] in [sdkjs#298](https://github.com/Euro-Office/sdkjs/pull/298)
* sdkjs: word: do not count list bullets as words (#212) by backportbot[bot] in [sdkjs#300](https://github.com/Euro-Office/sdkjs/pull/300)
* sdkjs: cell: autofit all selected rows (#214) by backportbot[bot] in [sdkjs#301](https://github.com/Euro-Office/sdkjs/pull/301)
* sdkjs: word: add up paragraph spacing under doNotUseHTMLParagraphAutoSpacing (#191) by backportbot[bot] in [sdkjs#303](https://github.com/Euro-Office/sdkjs/pull/303)
* sdkjs: common: metric twins for Times, Courier and their aliases (#186) by backportbot[bot] in [sdkjs#304](https://github.com/Euro-Office/sdkjs/pull/304)
* sdkjs: word: no second page break after a section moved by footnotes (#251) by backportbot[bot] in [sdkjs#297](https://github.com/Euro-Office/sdkjs/pull/297)
* sdkjs: cell: stop CELL("prefix") from compiling the cell style (#249) by backportbot[bot] in [sdkjs#302](https://github.com/Euro-Office/sdkjs/pull/302)
* sdkjs: cell: open workbooks with rich value fallbacks, no TypeErrors on bad formula flags by backportbot[bot] in [sdkjs#294](https://github.com/Euro-Office/sdkjs/pull/294)
* sdkjs: pdf: run custom form scripts in an isolated worker by backportbot[bot] in [sdkjs#336](https://github.com/Euro-Office/sdkjs/pull/336)
* core: RtfFile: free the OLE buffer when objdata is empty by juliusknorr in [core#497](https://github.com/Euro-Office/core/pull/497)
* core: rtf: reserve room for the terminator in the lexer read buffer by backportbot[bot] in [core#490](https://github.com/Euro-Office/core/pull/490)
* core: rtf: Fix token parsing EOF and getc ungetc after EOF by backportbot[bot] in [core#491](https://github.com/Euro-Office/core/pull/491)
* core: docx-renderer: repeat odd-length dash arrays instead of reading past the end by backportbot[bot] in [core#492](https://github.com/Euro-Office/core/pull/492)
* core: PdfFile: free pCodes on DrawText early returns by backportbot[bot] in [core#493](https://github.com/Euro-Office/core/pull/493)
* core: odf: give columns without a style the default width in the xlsx import by backportbot[bot] in [core#494](https://github.com/Euro-Office/core/pull/494)
* core: scientific format matching and add regression tests by backportbot[bot] in [core#495](https://github.com/Euro-Office/core/pull/495)
* core: rtf: RTF shape border color mapping (#83) by backportbot[bot] in [core#498](https://github.com/Euro-Office/core/pull/498)
* core: docfile: bound FKP reads in the DOC binary parser by backportbot[bot] in [core#488](https://github.com/Euro-Office/core/pull/488)
* core: fontengine: don't read past the font thumbnail buffer by juliusknorr in [core#538](https://github.com/Euro-Office/core/pull/538)
* core: RtfFile: stop RTF form fields from aborting the import by juliusknorr in [core#540](https://github.com/Euro-Office/core/pull/540)
* core: PdfFile: keep glyph ids outside the font out of the subset by backportbot[bot] in [core#489](https://github.com/Euro-Office/core/pull/489)
* core: OOXML/Binary: validate the CSV import code page by juliusknorr in [core#541](https://github.com/Euro-Office/core/pull/541)
* core: OdfFile: keep empty styled cells and rows, and the cells next to merged ranges, in XLSX -> ODS by backportbot[bot] in [core#543](https://github.com/Euro-Office/core/pull/543)
* core: xmlsec: check PKCS#7 signatures against the signed data by backportbot[bot] in [core#566](https://github.com/Euro-Office/core/pull/566)
* core: x2t: stop XLSX -> XLS crashes on unresolved drawings and charts by juliusknorr in [core#539](https://github.com/Euro-Office/core/pull/539)
* core: TxtFile: clang-tidy cleanup and read-buffer leak fix by juliusknorr in [core#537](https://github.com/Euro-Office/core/pull/537)
* document-server-integration: example: fetch callback links from the internal address by backportbot[bot] in [document-server-integration#25](https://github.com/Euro-Office/document-server-integration/pull/25)
* document-server-package: Pluginmanager script not installed due to rebranding by backportbot[bot] in [document-server-package#34](https://github.com/Euro-Office/document-server-package/pull/34)
* document-server-package: package: restore the Section 7(a) warranty term in debian/copyright by backportbot[bot] in [document-server-package#36](https://github.com/Euro-Office/document-server-package/pull/36)
* document-server-package: package: ship the plugin manager for every brand by backportbot[bot] in [document-server-package#35](https://github.com/Euro-Office/document-server-package/pull/35)

### Performance

* core: doctrenderer: convert texture metafiles once by backportbot[bot] in [core#496](https://github.com/Euro-Office/core/pull/496)
* document-server-package: nginx: compress responses to proxied requests by backportbot[bot] in [document-server-package#37](https://github.com/Euro-Office/document-server-package/pull/37)

### Other changes

* DocumentServer: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [DocumentServer#636](https://github.com/Euro-Office/DocumentServer/pull/636)
* DocumentServer: ci(release): move latest only for the highest stable tag by backportbot[bot] in [DocumentServer#642](https://github.com/Euro-Office/DocumentServer/pull/642)
* web-apps: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [web-apps#501](https://github.com/Euro-Office/web-apps/pull/501)
* sdkjs: ci: run checks on PRs to stable-* branches (backport of #117) by juliusknorr in [sdkjs#306](https://github.com/Euro-Office/sdkjs/pull/306)
* core: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [core#499](https://github.com/Euro-Office/core/pull/499)
* document-server-package: ci: sync conventional-commits workflow from organization template by backportbot[bot] in [document-server-package#38](https://github.com/Euro-Office/document-server-package/pull/38)

### Compare to v9.3.8

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/8f3597157ce1...ed023b42b5e6>
* server: <https://github.com/Euro-Office/server/compare/2e7a2a131061...6bf61ce9defa>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/f8d4506c130d...322de7741310>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/a1b8cac5d1bc...167ae72242ee>
* core: <https://github.com/Euro-Office/core/compare/0c489c97a84c...71e97af29efe>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/aedcb528d5f7...9261399c935f>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/7be57e6f967d...8bd2496707f9>

## v9.3.8

### Features

* DocumentServer: e2e: add eslint, prettier and make.sh tooling for frontend tests by bhumigopaniStarto in [DocumentServer#462](https://github.com/Euro-Office/DocumentServer/pull/462)
* DocumentServer: docker: ship DB schema in cluster-utils image under /scripts/schema by meisam-ui in [DocumentServer#484](https://github.com/Euro-Office/DocumentServer/pull/484)
* server: logger: report errors to Sentry when SENTRY_DSN is set by juliusknorr in [server#49](https://github.com/Euro-Office/server/pull/49)
* server: logger: tag errors with integrator referenceData by juliusknorr in [server#59](https://github.com/Euro-Office/server/pull/59)
* web-apps: documenteditor: show selection counts in the word count popup by martivilella in [web-apps#289](https://github.com/Euro-Office/web-apps/pull/289)
* sdkjs: word: add selection statistics API by martivilella in [sdkjs#98](https://github.com/Euro-Office/sdkjs/pull/98)
* core: Android build by rikled in [core#182](https://github.com/Euro-Office/core/pull/182)
* core: Move the third-party remote cache to S3 (eo-build-assets) by rikled in [core#178](https://github.com/Euro-Office/core/pull/178)
* document-server-package: nginx: add a Content-Security-Policy to the editor documents by chrip in [document-server-package#16](https://github.com/Euro-Office/document-server-package/pull/16)

### Bug fixes

* DocumentServer: docker: bind-mount packages instead of copying them by karlivory in [DocumentServer#451](https://github.com/Euro-Office/DocumentServer/pull/451)
* DocumentServer: docker: refresh OS packages on every daily build by juliusknorr in [DocumentServer#475](https://github.com/Euro-Office/DocumentServer/pull/475)
* DocumentServer: docker: add clang/llvm/lld and unzip to the develop image by robintel in [DocumentServer#443](https://github.com/Euro-Office/DocumentServer/pull/443)
* DocumentServer: normalize boolean input in entrypoint scripts by rikled in [DocumentServer#391](https://github.com/Euro-Office/DocumentServer/pull/391)
* DocumentServer: orchestrated: drop the chmod on FileConverter/bin in the font init by chrip in [DocumentServer#502](https://github.com/Euro-Office/DocumentServer/pull/502)
* server: server: clean up runtime config watcher on shutdown by nvanlaerebeke in [server#52](https://github.com/Euro-Office/server/pull/52)
* server: credit Google for the Material Symbols icons by juliusknorr in [server#67](https://github.com/Euro-Office/server/pull/67)
* server: branding: point installation instructions link at Euro-Office docs by NotAFlightRisk in [server#70](https://github.com/Euro-Office/server/pull/70)
* web-apps: l10n: a quality review of the Danish translation across all editors by bargib in [web-apps#329](https://github.com/Euro-Office/web-apps/pull/329)
* web-apps: mobile: don't crash in uk/pl locales due to undefined license warning translation by nykula in [web-apps#185](https://github.com/Euro-Office/web-apps/pull/185)
* web-apps: de: show the icons in the wrapping style and page number pickers by bargib in [web-apps#320](https://github.com/Euro-Office/web-apps/pull/320)
* web-apps: tips: drop the "Learn more" links to the ONLYOFFICE blog by bargib in [web-apps#354](https://github.com/Euro-Office/web-apps/pull/354)
* web-apps: l10n: fix typo in Danish track changes menu by bargib in [web-apps#361](https://github.com/Euro-Office/web-apps/pull/361)
* web-apps: Adding missing suggest_url to config.json by Aiiaiiio in [web-apps#365](https://github.com/Euro-Office/web-apps/pull/365)
* web-apps: header: use header icon colour for symbols on light themes by rikled in [web-apps#366](https://github.com/Euro-Office/web-apps/pull/366)
* sdkjs: use the standard wheel event in all editors (restores PDF scrolling in Chromium) by chrip in [sdkjs#110](https://github.com/Euro-Office/sdkjs/pull/110)
* sdkjs: word: skip unused built-in table styles equal to the defaults on save by delmarguillen in [sdkjs#112](https://github.com/Euro-Office/sdkjs/pull/112)
* core: Build amd64 desktop on Rocky Linux 9 (fixes Euro-Office/DesktopEditors#122) by rikled in [core#165](https://github.com/Euro-Office/core/pull/165)
* core: make zlib a 3rdparty dep by Aiiaiiio in [core#183](https://github.com/Euro-Office/core/pull/183)
* core: boost: name the MSVC toolset for bootstrap on Visual Studio 2026 by rikled in [core#185](https://github.com/Euro-Office/core/pull/185)
* core: minizip: disable libbsd for the WASM build by rikled in [core#188](https://github.com/Euro-Office/core/pull/188)
* core: Fixing minizip-ng build for macOS by Aiiaiiio in [core#192](https://github.com/Euro-Office/core/pull/192)
* core: libxml2 update by Aiiaiiio in [core#193](https://github.com/Euro-Office/core/pull/193)
* core: test: pass narrow UTF-8 paths to X2T_Convert in OOXML/test by robintel in [core#166](https://github.com/Euro-Office/core/pull/166)
* core: csv: drop empty row added for UTF-8 files ending with a line break by robintel in [core#170](https://github.com/Euro-Office/core/pull/170)
* core: xlsx: preserve pivot cache records on XLSB to XLSX conversion by robintel in [core#169](https://github.com/Euro-Office/core/pull/169)
* core: vsdx: Fix detection extension for empty vsdx by coffeemakr in [core#197](https://github.com/Euro-Office/core/pull/197)
* core: officeutils: restore compatible ZIP headers for saved documents by rikled in [core#289](https://github.com/Euro-Office/core/pull/289)
* core: zlib-ng-wasm: build minizip-ng with deflate support by rikled in [core#322](https://github.com/Euro-Office/core/pull/322)
* document-server-integration: credit Google for the Material Symbols icons by juliusknorr in [document-server-integration#19](https://github.com/Euro-Office/document-server-integration/pull/19)
* document-server-integration: docker: normalize JWT_ENABLED in example entrypoint by rikled in [document-server-integration#21](https://github.com/Euro-Office/document-server-integration/pull/21)
* document-server-package: rpm: make msttcore-fonts-installer optional by juliusknorr in [document-server-package#19](https://github.com/Euro-Office/document-server-package/pull/19)
* document-server-package: package: declare AGPL, CC BY-SA and third-party licences per file class by juliusknorr in [document-server-package#21](https://github.com/Euro-Office/document-server-package/pull/21)
* document-server-package: packaging: let root own what the root scripts execute by chrip in [document-server-package#24](https://github.com/Euro-Office/document-server-package/pull/24)

### Performance

* web-apps: help: replace GIFs with WebM/MP4 and recompress PNGs by juliusknorr in [web-apps#352](https://github.com/Euro-Office/web-apps/pull/352)
* sdkjs: word: ⚡ check for table cell content before IsUseInDocument in section updates by moodyjmz in [sdkjs#123](https://github.com/Euro-Office/sdkjs/pull/123)
* sdkjs: cell: index area listeners to speed up the circular-reference check by MonaAghili in [sdkjs#119](https://github.com/Euro-Office/sdkjs/pull/119)
* document-server-package: package: hardlink duplicate web-apps files in deb and rpm by juliusknorr in [document-server-package#20](https://github.com/Euro-Office/document-server-package/pull/20)

### Other changes

* DocumentServer: ci: pass third-party cache credentials to the core build by juliusknorr in [DocumentServer#447](https://github.com/Euro-Office/DocumentServer/pull/447)
* DocumentServer: ci: reuse the registry build cache across commits by juliusknorr in [DocumentServer#446](https://github.com/Euro-Office/DocumentServer/pull/446)
* DocumentServer: ci: auto-approve and auto-merge non-major renovate updates by juliusknorr in [DocumentServer#454](https://github.com/Euro-Office/DocumentServer/pull/454)
* DocumentServer: chore(deps): update actions/download-artifact action to v8.0.2 by renovate[bot] in [DocumentServer#445](https://github.com/Euro-Office/DocumentServer/pull/445)
* DocumentServer: chore(deps): update actions/setup-node action to v6.5.0 by renovate[bot] in [DocumentServer#298](https://github.com/Euro-Office/DocumentServer/pull/298)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#455](https://github.com/Euro-Office/DocumentServer/pull/455)
* DocumentServer: chore(deps): update docker/setup-buildx-action action to v4.4.1 by renovate[bot] in [DocumentServer#372](https://github.com/Euro-Office/DocumentServer/pull/372)
* DocumentServer: chore(deps): update zizmorcore/zizmor-action action to v0.7.1 by renovate[bot] in [DocumentServer#354](https://github.com/Euro-Office/DocumentServer/pull/354)
* DocumentServer: chore(deps): update actions/upload-artifact action to v7.0.2 by renovate[bot] in [DocumentServer#456](https://github.com/Euro-Office/DocumentServer/pull/456)
* DocumentServer: chore(deps): update dependency @playwright/test to v1.64.1 by renovate[bot] in [DocumentServer#340](https://github.com/Euro-Office/DocumentServer/pull/340)
* DocumentServer: chore(deps): update dependency @types/node to v22.20.5 by renovate[bot] in [DocumentServer#164](https://github.com/Euro-Office/DocumentServer/pull/164)
* DocumentServer: chore(deps): update dependency typescript to v7 by renovate[bot] in [DocumentServer#459](https://github.com/Euro-Office/DocumentServer/pull/459)
* DocumentServer: chore(deps): update actions/setup-node action to v7 by renovate[bot] in [DocumentServer#379](https://github.com/Euro-Office/DocumentServer/pull/379)
* DocumentServer: chore(deps): update zizmorcore/zizmor-action action to v0.8.0 by renovate[bot] in [DocumentServer#471](https://github.com/Euro-Office/DocumentServer/pull/471)
* DocumentServer: chore(deps): update actions/setup-node action to v7 by renovate[bot] in [DocumentServer#472](https://github.com/Euro-Office/DocumentServer/pull/472)
* DocumentServer: chore(deps): update docker/login-action action to v4.7.0 by renovate[bot] in [DocumentServer#457](https://github.com/Euro-Office/DocumentServer/pull/457)
* DocumentServer: chore(deps): update dependency node to v26 by renovate[bot] in [DocumentServer#477](https://github.com/Euro-Office/DocumentServer/pull/477)
* DocumentServer: ci(dev-images): reuse the main build cache and report cache hits by meisam-ui in [DocumentServer#463](https://github.com/Euro-Office/DocumentServer/pull/463)
* DocumentServer: chore(deps): update docker/bake-action action to v7.5.0 by renovate[bot] in [DocumentServer#460](https://github.com/Euro-Office/DocumentServer/pull/460)
* DocumentServer: ci: build vX.Y.Z-N tags as stable patch builds by juliusknorr in [DocumentServer#478](https://github.com/Euro-Office/DocumentServer/pull/478)
* DocumentServer: ci(update-submodules): authenticate the clones of private submodules by rikled in [DocumentServer#487](https://github.com/Euro-Office/DocumentServer/pull/487)
* DocumentServer: chore(deps): update dependency typescript-eslint to v8.72.1 by renovate[bot] in [DocumentServer#488](https://github.com/Euro-Office/DocumentServer/pull/488)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#464](https://github.com/Euro-Office/DocumentServer/pull/464)
* DocumentServer: chore(deps): update dependency @types/node to v26.6.6 by renovate[bot] in [DocumentServer#495](https://github.com/Euro-Office/DocumentServer/pull/495)
* DocumentServer: build(docker): make BuildKit cache root configurable by nvanlaerebeke in [DocumentServer#403](https://github.com/Euro-Office/DocumentServer/pull/403)
* DocumentServer: build(docker): make BuildKit cache root configurable by meisam-ui in [DocumentServer#499](https://github.com/Euro-Office/DocumentServer/pull/499)
* DocumentServer: chore(deps): update dependency eslint to v10.14.0 by renovate[bot] in [DocumentServer#501](https://github.com/Euro-Office/DocumentServer/pull/501)
* DocumentServer: ci: split build and release, build only the e2e image on pull requests by juliusknorr in [DocumentServer#452](https://github.com/Euro-Office/DocumentServer/pull/452)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#493](https://github.com/Euro-Office/DocumentServer/pull/493)
* DocumentServer: chore(release): v9.3.8-rc.1 by eo-robot in [DocumentServer#508](https://github.com/Euro-Office/DocumentServer/pull/508)
* server: ci: switch S3 storage tests to pgsty/minio by juliusknorr in [server#63](https://github.com/Euro-Office/server/pull/63)
* server: build: bump Node to 24 LTS by juliusknorr in [server#62](https://github.com/Euro-Office/server/pull/62)
* web-apps: i18n(fr): add the 40 missing French strings across all editors by SamsGuamejy in [web-apps#334](https://github.com/Euro-Office/web-apps/pull/334)
* web-apps: chore(deps): update github/codeql-action action to v4.39.1 by renovate[bot] in [web-apps#355](https://github.com/Euro-Office/web-apps/pull/355)
* web-apps: chore(deps): update actions/setup-python action to v7.1.0 by renovate[bot] in [web-apps#356](https://github.com/Euro-Office/web-apps/pull/356)
* web-apps: chore(deps): update dependency webpack to v5.112.1 by renovate[bot] in [web-apps#358](https://github.com/Euro-Office/web-apps/pull/358)
* web-apps: chore(deps): update dependency webpack to v5.112.2 by renovate[bot] in [web-apps#359](https://github.com/Euro-Office/web-apps/pull/359)
* web-apps: refactor(common): remove unused Switcher.setThumbPosition by juliusknorr in [web-apps#349](https://github.com/Euro-Office/web-apps/pull/349)
* web-apps: chore(deps): update dependency webpack-cli to v7.3.0 by renovate[bot] in [web-apps#373](https://github.com/Euro-Office/web-apps/pull/373)
* web-apps: chore(deps): update dependency webpack-cli to v7.3.1 by renovate[bot] in [web-apps#374](https://github.com/Euro-Office/web-apps/pull/374)
* sdkjs: build: sdkjs for the mobile editors' engine by rikled in [sdkjs#121](https://github.com/Euro-Office/sdkjs/pull/121)
* sdkjs: ci: auto-approve and auto-merge non-major renovate updates by juliusknorr in [sdkjs#118](https://github.com/Euro-Office/sdkjs/pull/118)
* sdkjs: chore(deps): pin dependencies by renovate[bot] in [sdkjs#129](https://github.com/Euro-Office/sdkjs/pull/129)
* sdkjs: chore(deps): update actions/upload-artifact action to v7 by renovate[bot] in [sdkjs#102](https://github.com/Euro-Office/sdkjs/pull/102)
* core: ci: mount third-party cache credentials in the core stage by juliusknorr in [core#177](https://github.com/Euro-Office/core/pull/177)
* core: fix(deps): bump brotli to v1.2.1 by juliusknorr in [core#184](https://github.com/Euro-Office/core/pull/184)
* core: test(odf): verify the TestEnv conversion produces a valid package by robintel in [core#167](https://github.com/Euro-Office/core/pull/167)
* core: test(rtf): add unit suite for the RTF lexer by robintel in [core#174](https://github.com/Euro-Office/core/pull/174)
* core: ci: cancel superseded pull request builds by juliusknorr in [core#195](https://github.com/Euro-Office/core/pull/195)
* core: ci: pull core-base from docker-ci, build it only when missing by juliusknorr in [core#201](https://github.com/Euro-Office/core/pull/201)
* core: ci: run macOS jobs on macos-15 by juliusknorr in [core#200](https://github.com/Euro-Office/core/pull/200)
* document-server-integration: fix(deps): build the nodejs example with Node 26 by juliusknorr in [document-server-integration#20](https://github.com/Euro-Office/document-server-integration/pull/20)

### Compare to v9.3.7-1

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/6ba1e1318785...8478a02af143>
* server: <https://github.com/Euro-Office/server/compare/a924935680de...2e7a2a131061>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/ce0ba4954581...f8d4506c130d>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/40d9b7780f11...a1b8cac5d1bc>
* core: <https://github.com/Euro-Office/core/compare/afb3f233704b...0c489c97a84c>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/d88f09562d0f...aedcb528d5f7>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/c695b1b421ee...7be57e6f967d>

## v9.3.8-rc.1

### Features

* DocumentServer: e2e: add eslint, prettier and make.sh tooling for frontend tests by bhumigopaniStarto in [DocumentServer#462](https://github.com/Euro-Office/DocumentServer/pull/462)
* DocumentServer: docker: ship DB schema in cluster-utils image under /scripts/schema by meisam-ui in [DocumentServer#484](https://github.com/Euro-Office/DocumentServer/pull/484)
* server: logger: report errors to Sentry when SENTRY_DSN is set by juliusknorr in [server#49](https://github.com/Euro-Office/server/pull/49)
* server: logger: tag errors with integrator referenceData by juliusknorr in [server#59](https://github.com/Euro-Office/server/pull/59)
* web-apps: documenteditor: show selection counts in the word count popup by martivilella in [web-apps#289](https://github.com/Euro-Office/web-apps/pull/289)
* sdkjs: word: add selection statistics API by martivilella in [sdkjs#98](https://github.com/Euro-Office/sdkjs/pull/98)
* core: Android build by rikled in [core#182](https://github.com/Euro-Office/core/pull/182)
* core: Move the third-party remote cache to S3 (eo-build-assets) by rikled in [core#178](https://github.com/Euro-Office/core/pull/178)
* document-server-package: nginx: add a Content-Security-Policy to the editor documents by chrip in [document-server-package#16](https://github.com/Euro-Office/document-server-package/pull/16)

### Bug fixes

* DocumentServer: docker: bind-mount packages instead of copying them by karlivory in [DocumentServer#451](https://github.com/Euro-Office/DocumentServer/pull/451)
* DocumentServer: docker: refresh OS packages on every daily build by juliusknorr in [DocumentServer#475](https://github.com/Euro-Office/DocumentServer/pull/475)
* DocumentServer: docker: add clang/llvm/lld and unzip to the develop image by robintel in [DocumentServer#443](https://github.com/Euro-Office/DocumentServer/pull/443)
* DocumentServer: normalize boolean input in entrypoint scripts by rikled in [DocumentServer#391](https://github.com/Euro-Office/DocumentServer/pull/391)
* DocumentServer: orchestrated: drop the chmod on FileConverter/bin in the font init by chrip in [DocumentServer#502](https://github.com/Euro-Office/DocumentServer/pull/502)
* server: server: clean up runtime config watcher on shutdown by nvanlaerebeke in [server#52](https://github.com/Euro-Office/server/pull/52)
* server: credit Google for the Material Symbols icons by juliusknorr in [server#67](https://github.com/Euro-Office/server/pull/67)
* server: branding: point installation instructions link at Euro-Office docs by NotAFlightRisk in [server#70](https://github.com/Euro-Office/server/pull/70)
* web-apps: l10n: a quality review of the Danish translation across all editors by bargib in [web-apps#329](https://github.com/Euro-Office/web-apps/pull/329)
* web-apps: mobile: don't crash in uk/pl locales due to undefined license warning translation by nykula in [web-apps#185](https://github.com/Euro-Office/web-apps/pull/185)
* web-apps: de: show the icons in the wrapping style and page number pickers by bargib in [web-apps#320](https://github.com/Euro-Office/web-apps/pull/320)
* web-apps: tips: drop the "Learn more" links to the ONLYOFFICE blog by bargib in [web-apps#354](https://github.com/Euro-Office/web-apps/pull/354)
* web-apps: l10n: fix typo in Danish track changes menu by bargib in [web-apps#361](https://github.com/Euro-Office/web-apps/pull/361)
* web-apps: Adding missing suggest_url to config.json by Aiiaiiio in [web-apps#365](https://github.com/Euro-Office/web-apps/pull/365)
* web-apps: header: use header icon colour for symbols on light themes by rikled in [web-apps#366](https://github.com/Euro-Office/web-apps/pull/366)
* sdkjs: use the standard wheel event in all editors (restores PDF scrolling in Chromium) by chrip in [sdkjs#110](https://github.com/Euro-Office/sdkjs/pull/110)
* sdkjs: word: skip unused built-in table styles equal to the defaults on save by delmarguillen in [sdkjs#112](https://github.com/Euro-Office/sdkjs/pull/112)
* core: Build amd64 desktop on Rocky Linux 9 (fixes Euro-Office/DesktopEditors#122) by rikled in [core#165](https://github.com/Euro-Office/core/pull/165)
* core: make zlib a 3rdparty dep by Aiiaiiio in [core#183](https://github.com/Euro-Office/core/pull/183)
* core: boost: name the MSVC toolset for bootstrap on Visual Studio 2026 by rikled in [core#185](https://github.com/Euro-Office/core/pull/185)
* core: minizip: disable libbsd for the WASM build by rikled in [core#188](https://github.com/Euro-Office/core/pull/188)
* core: Fixing minizip-ng build for macOS by Aiiaiiio in [core#192](https://github.com/Euro-Office/core/pull/192)
* core: libxml2 update by Aiiaiiio in [core#193](https://github.com/Euro-Office/core/pull/193)
* core: test: pass narrow UTF-8 paths to X2T_Convert in OOXML/test by robintel in [core#166](https://github.com/Euro-Office/core/pull/166)
* core: csv: drop empty row added for UTF-8 files ending with a line break by robintel in [core#170](https://github.com/Euro-Office/core/pull/170)
* core: xlsx: preserve pivot cache records on XLSB to XLSX conversion by robintel in [core#169](https://github.com/Euro-Office/core/pull/169)
* core: vsdx: Fix detection extension for empty vsdx by coffeemakr in [core#197](https://github.com/Euro-Office/core/pull/197)
* document-server-integration: credit Google for the Material Symbols icons by juliusknorr in [document-server-integration#19](https://github.com/Euro-Office/document-server-integration/pull/19)
* document-server-integration: docker: normalize JWT_ENABLED in example entrypoint by rikled in [document-server-integration#21](https://github.com/Euro-Office/document-server-integration/pull/21)
* document-server-package: rpm: make msttcore-fonts-installer optional by juliusknorr in [document-server-package#19](https://github.com/Euro-Office/document-server-package/pull/19)
* document-server-package: package: declare AGPL, CC BY-SA and third-party licences per file class by juliusknorr in [document-server-package#21](https://github.com/Euro-Office/document-server-package/pull/21)

### Performance

* web-apps: help: replace GIFs with WebM/MP4 and recompress PNGs by juliusknorr in [web-apps#352](https://github.com/Euro-Office/web-apps/pull/352)
* sdkjs: word: ⚡ check for table cell content before IsUseInDocument in section updates by moodyjmz in [sdkjs#123](https://github.com/Euro-Office/sdkjs/pull/123)
* sdkjs: cell: index area listeners to speed up the circular-reference check by MonaAghili in [sdkjs#119](https://github.com/Euro-Office/sdkjs/pull/119)
* document-server-package: package: hardlink duplicate web-apps files in deb and rpm by juliusknorr in [document-server-package#20](https://github.com/Euro-Office/document-server-package/pull/20)

### Other changes

* DocumentServer: ci: pass third-party cache credentials to the core build by juliusknorr in [DocumentServer#447](https://github.com/Euro-Office/DocumentServer/pull/447)
* DocumentServer: ci: reuse the registry build cache across commits by juliusknorr in [DocumentServer#446](https://github.com/Euro-Office/DocumentServer/pull/446)
* DocumentServer: ci: auto-approve and auto-merge non-major renovate updates by juliusknorr in [DocumentServer#454](https://github.com/Euro-Office/DocumentServer/pull/454)
* DocumentServer: chore(deps): update actions/download-artifact action to v8.0.2 by renovate[bot] in [DocumentServer#445](https://github.com/Euro-Office/DocumentServer/pull/445)
* DocumentServer: chore(deps): update actions/setup-node action to v6.5.0 by renovate[bot] in [DocumentServer#298](https://github.com/Euro-Office/DocumentServer/pull/298)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#455](https://github.com/Euro-Office/DocumentServer/pull/455)
* DocumentServer: chore(deps): update docker/setup-buildx-action action to v4.4.1 by renovate[bot] in [DocumentServer#372](https://github.com/Euro-Office/DocumentServer/pull/372)
* DocumentServer: chore(deps): update zizmorcore/zizmor-action action to v0.7.1 by renovate[bot] in [DocumentServer#354](https://github.com/Euro-Office/DocumentServer/pull/354)
* DocumentServer: chore(deps): update actions/upload-artifact action to v7.0.2 by renovate[bot] in [DocumentServer#456](https://github.com/Euro-Office/DocumentServer/pull/456)
* DocumentServer: chore(deps): update dependency @playwright/test to v1.64.1 by renovate[bot] in [DocumentServer#340](https://github.com/Euro-Office/DocumentServer/pull/340)
* DocumentServer: chore(deps): update dependency @types/node to v22.20.5 by renovate[bot] in [DocumentServer#164](https://github.com/Euro-Office/DocumentServer/pull/164)
* DocumentServer: chore(deps): update dependency typescript to v7 by renovate[bot] in [DocumentServer#459](https://github.com/Euro-Office/DocumentServer/pull/459)
* DocumentServer: chore(deps): update actions/setup-node action to v7 by renovate[bot] in [DocumentServer#379](https://github.com/Euro-Office/DocumentServer/pull/379)
* DocumentServer: chore(deps): update zizmorcore/zizmor-action action to v0.8.0 by renovate[bot] in [DocumentServer#471](https://github.com/Euro-Office/DocumentServer/pull/471)
* DocumentServer: chore(deps): update actions/setup-node action to v7 by renovate[bot] in [DocumentServer#472](https://github.com/Euro-Office/DocumentServer/pull/472)
* DocumentServer: chore(deps): update docker/login-action action to v4.7.0 by renovate[bot] in [DocumentServer#457](https://github.com/Euro-Office/DocumentServer/pull/457)
* DocumentServer: chore(deps): update dependency node to v26 by renovate[bot] in [DocumentServer#477](https://github.com/Euro-Office/DocumentServer/pull/477)
* DocumentServer: ci(dev-images): reuse the main build cache and report cache hits by meisam-ui in [DocumentServer#463](https://github.com/Euro-Office/DocumentServer/pull/463)
* DocumentServer: chore(deps): update docker/bake-action action to v7.5.0 by renovate[bot] in [DocumentServer#460](https://github.com/Euro-Office/DocumentServer/pull/460)
* DocumentServer: ci: build vX.Y.Z-N tags as stable patch builds by juliusknorr in [DocumentServer#478](https://github.com/Euro-Office/DocumentServer/pull/478)
* DocumentServer: ci(update-submodules): authenticate the clones of private submodules by rikled in [DocumentServer#487](https://github.com/Euro-Office/DocumentServer/pull/487)
* DocumentServer: chore(deps): update dependency typescript-eslint to v8.72.1 by renovate[bot] in [DocumentServer#488](https://github.com/Euro-Office/DocumentServer/pull/488)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#464](https://github.com/Euro-Office/DocumentServer/pull/464)
* DocumentServer: chore(deps): update dependency @types/node to v26.6.6 by renovate[bot] in [DocumentServer#495](https://github.com/Euro-Office/DocumentServer/pull/495)
* DocumentServer: build(docker): make BuildKit cache root configurable by nvanlaerebeke in [DocumentServer#403](https://github.com/Euro-Office/DocumentServer/pull/403)
* DocumentServer: build(docker): make BuildKit cache root configurable by meisam-ui in [DocumentServer#499](https://github.com/Euro-Office/DocumentServer/pull/499)
* DocumentServer: chore(deps): update dependency eslint to v10.14.0 by renovate[bot] in [DocumentServer#501](https://github.com/Euro-Office/DocumentServer/pull/501)
* DocumentServer: ci: split build and release, build only the e2e image on pull requests by juliusknorr in [DocumentServer#452](https://github.com/Euro-Office/DocumentServer/pull/452)
* DocumentServer: chore: update submodules to latest main branch by rikled in [DocumentServer#493](https://github.com/Euro-Office/DocumentServer/pull/493)
* server: ci: switch S3 storage tests to pgsty/minio by juliusknorr in [server#63](https://github.com/Euro-Office/server/pull/63)
* server: build: bump Node to 24 LTS by juliusknorr in [server#62](https://github.com/Euro-Office/server/pull/62)
* web-apps: i18n(fr): add the 40 missing French strings across all editors by SamsGuamejy in [web-apps#334](https://github.com/Euro-Office/web-apps/pull/334)
* web-apps: chore(deps): update github/codeql-action action to v4.39.1 by renovate[bot] in [web-apps#355](https://github.com/Euro-Office/web-apps/pull/355)
* web-apps: chore(deps): update actions/setup-python action to v7.1.0 by renovate[bot] in [web-apps#356](https://github.com/Euro-Office/web-apps/pull/356)
* web-apps: chore(deps): update dependency webpack to v5.112.1 by renovate[bot] in [web-apps#358](https://github.com/Euro-Office/web-apps/pull/358)
* web-apps: chore(deps): update dependency webpack to v5.112.2 by renovate[bot] in [web-apps#359](https://github.com/Euro-Office/web-apps/pull/359)
* web-apps: refactor(common): remove unused Switcher.setThumbPosition by juliusknorr in [web-apps#349](https://github.com/Euro-Office/web-apps/pull/349)
* web-apps: chore(deps): update dependency webpack-cli to v7.3.0 by renovate[bot] in [web-apps#373](https://github.com/Euro-Office/web-apps/pull/373)
* web-apps: chore(deps): update dependency webpack-cli to v7.3.1 by renovate[bot] in [web-apps#374](https://github.com/Euro-Office/web-apps/pull/374)
* sdkjs: build: sdkjs for the mobile editors' engine by rikled in [sdkjs#121](https://github.com/Euro-Office/sdkjs/pull/121)
* sdkjs: ci: auto-approve and auto-merge non-major renovate updates by juliusknorr in [sdkjs#118](https://github.com/Euro-Office/sdkjs/pull/118)
* sdkjs: chore(deps): pin dependencies by renovate[bot] in [sdkjs#129](https://github.com/Euro-Office/sdkjs/pull/129)
* sdkjs: chore(deps): update actions/upload-artifact action to v7 by renovate[bot] in [sdkjs#102](https://github.com/Euro-Office/sdkjs/pull/102)
* core: ci: mount third-party cache credentials in the core stage by juliusknorr in [core#177](https://github.com/Euro-Office/core/pull/177)
* core: fix(deps): bump brotli to v1.2.1 by juliusknorr in [core#184](https://github.com/Euro-Office/core/pull/184)
* core: test(odf): verify the TestEnv conversion produces a valid package by robintel in [core#167](https://github.com/Euro-Office/core/pull/167)
* core: test(rtf): add unit suite for the RTF lexer by robintel in [core#174](https://github.com/Euro-Office/core/pull/174)
* core: ci: cancel superseded pull request builds by juliusknorr in [core#195](https://github.com/Euro-Office/core/pull/195)
* core: ci: pull core-base from docker-ci, build it only when missing by juliusknorr in [core#201](https://github.com/Euro-Office/core/pull/201)
* core: ci: run macOS jobs on macos-15 by juliusknorr in [core#200](https://github.com/Euro-Office/core/pull/200)
* document-server-integration: fix(deps): build the nodejs example with Node 26 by juliusknorr in [document-server-integration#20](https://github.com/Euro-Office/document-server-integration/pull/20)

### Compare to v9.3.7-1

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/6ba1e1318785...4b107f80ec6e>
* server: <https://github.com/Euro-Office/server/compare/a924935680de...2e7a2a131061>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/ce0ba4954581...f8d4506c130d>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/40d9b7780f11...a1b8cac5d1bc>
* core: <https://github.com/Euro-Office/core/compare/afb3f233704b...5da2abf0c607>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/d88f09562d0f...aedcb528d5f7>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/c695b1b421ee...fbd85f29e591>

## v9.3.7-1

### Bug fixes

* DocumentServer: docker: refresh OS packages on every daily build by juliusknorr in [DocumentServer#480](https://github.com/Euro-Office/DocumentServer/pull/480)

### Other changes

* DocumentServer: ci: build vX.Y.Z-N tags as stable patch builds by juliusknorr in [DocumentServer#479](https://github.com/Euro-Office/DocumentServer/pull/479)
* core: fix(deps): bump brotli to v1.2.1 by juliusknorr in [core#189](https://github.com/Euro-Office/core/pull/189)

### Compare to v9.3.7

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/e8d67f92c8a8...41a1285ce046>
* core: <https://github.com/Euro-Office/core/compare/a4a1ba1e9c8e...afb3f233704b>

## v9.3.7

### Other changes

* server: build: bump Node to 24 LTS (stable-9.3.7) by juliusknorr in [server#66](https://github.com/Euro-Office/server/pull/66)

### Compare to v9.3.6

* server: <https://github.com/Euro-Office/server/compare/044184a530ef...a924935680de>

## v9.3.6

### Features

* DocumentServer: develop: raise upload limits to 500 MB in dev setups by juliusknorr in [DocumentServer#420](https://github.com/Euro-Office/DocumentServer/pull/420)
* DocumentServer: add nextcloud release workflow, put nextcloud office ssh push into separate step by rikled in [DocumentServer#421](https://github.com/Euro-Office/DocumentServer/pull/421)
* DocumentServer: ci: add dev branch image pipeline by meisam-ui in [DocumentServer#405](https://github.com/Euro-Office/DocumentServer/pull/405)
* web-apps: about: show build commits and Euro-Office legal notice by juliusknorr in [web-apps#332](https://github.com/Euro-Office/web-apps/pull/332)

### Bug fixes

* DocumentServer: Command for starting example server shown in web view by rikled in [DocumentServer#294](https://github.com/Euro-Office/DocumentServer/pull/294)
* DocumentServer: docker: sync example app JWT config with document server by rikled in [DocumentServer#397](https://github.com/Euro-Office/DocumentServer/pull/397)
* DocumentServer: docker: stop postgres before committing the standalone image layer by belst in [DocumentServer#427](https://github.com/Euro-Office/DocumentServer/pull/427)
* web-apps: Fixing support and help URLs by Aiiaiiio in [web-apps#335](https://github.com/Euro-Office/web-apps/pull/335)
* web-apps: common: draw svgicon button icons again by bargib in [web-apps#321](https://github.com/Euro-Office/web-apps/pull/321)
* web-apps: collapse empty icon svgs inflating language menus (#165) by moodyjmz in [web-apps#167](https://github.com/Euro-Office/web-apps/pull/167)
* web-apps: de-mobile: keep documents editable on mobile with forceView=false by jpxd in [web-apps#336](https://github.com/Euro-Office/web-apps/pull/336)
* web-apps: l10n: the diagram viewer in Danish by bargib in [web-apps#328](https://github.com/Euro-Office/web-apps/pull/328)
* web-apps: theme: hide the accent strip during the slideshow by bargib in [web-apps#346](https://github.com/Euro-Office/web-apps/pull/346)
* core: linux: stop libgraphics and PdfFile from exporting bundled third-party symbols by rikled in [core#164](https://github.com/Euro-Office/core/pull/164)
* core: odf: avoid crash on custom shape with empty formula by juliusknorr in [core#161](https://github.com/Euro-Office/core/pull/161)

### Other changes

* DocumentServer: chore: version bump to 9.3.5 by DmySyz in [DocumentServer#412](https://github.com/Euro-Office/DocumentServer/pull/412)
* DocumentServer: Update README.md by ervee in [DocumentServer#418](https://github.com/Euro-Office/DocumentServer/pull/418)
* DocumentServer: docs(AGENTS.md): Add note about copyright and licenses by juliusknorr in [DocumentServer#380](https://github.com/Euro-Office/DocumentServer/pull/380)
* DocumentServer: build: pass build commits to web-apps for the About dialog by juliusknorr in [DocumentServer#419](https://github.com/Euro-Office/DocumentServer/pull/419)
* DocumentServer: ci: sync workflows from organization templates by eo-robot in [DocumentServer#423](https://github.com/Euro-Office/DocumentServer/pull/423)
* DocumentServer: docs: add install section by juliusknorr in [DocumentServer#426](https://github.com/Euro-Office/DocumentServer/pull/426)
* DocumentServer: chore(deps): update docker/bake-action action to v7 by renovate[bot] in [DocumentServer#194](https://github.com/Euro-Office/DocumentServer/pull/194)
* DocumentServer: ci: keep :latest for stable tags, add test build outputs by juliusknorr in [DocumentServer#431](https://github.com/Euro-Office/DocumentServer/pull/431)
* DocumentServer: ci: drop vX.Y.Z+N rebuild tags by juliusknorr in [DocumentServer#406](https://github.com/Euro-Office/DocumentServer/pull/406)
* DocumentServer: ci: share the clone cache between hosted and self-hosted runners by juliusknorr in [DocumentServer#435](https://github.com/Euro-Office/DocumentServer/pull/435)
* DocumentServer: refactor(e2e): move playwright tests into e2e/frontend by bhumigopaniStarto in [DocumentServer#429](https://github.com/Euro-Office/DocumentServer/pull/429)
* DocumentServer: chore(release): v9.3.6-rc.1 by eo-robot in [DocumentServer#448](https://github.com/Euro-Office/DocumentServer/pull/448)
* server: ci: sync workflows from organization templates by eo-robot in [server#55](https://github.com/Euro-Office/server/pull/55)
* server: ci: sync workflows from organization templates by eo-robot in [server#56](https://github.com/Euro-Office/server/pull/56)
* web-apps: chore(deps): update dependency python to 3.15 by renovate[bot] in [web-apps#326](https://github.com/Euro-Office/web-apps/pull/326)
* web-apps: ci: sync workflows from organization templates by eo-robot in [web-apps#337](https://github.com/Euro-Office/web-apps/pull/337)
* web-apps: ci: sync workflows from organization templates by eo-robot in [web-apps#338](https://github.com/Euro-Office/web-apps/pull/338)
* web-apps: chore(deps): update github/codeql-action action to v4.39.0 by renovate[bot] in [web-apps#341](https://github.com/Euro-Office/web-apps/pull/341)
* web-apps: chore(deps): update dependency webpack to v5.112.0 by renovate[bot] in [web-apps#342](https://github.com/Euro-Office/web-apps/pull/342)
* web-apps: chore(l10n): update translations by hosted-weblate[bot] in [web-apps#318](https://github.com/Euro-Office/web-apps/pull/318)
* web-apps: chore(l10n): update translations by hosted-weblate[bot] in [web-apps#344](https://github.com/Euro-Office/web-apps/pull/344)
* web-apps: test(i18n): add generic locale parity validation by Dragonk in [web-apps#198](https://github.com/Euro-Office/web-apps/pull/198)
* web-apps: chore(pl): complete Polish desktop locale coverage by Dragonk in [web-apps#200](https://github.com/Euro-Office/web-apps/pull/200)
* web-apps: chore(pl): complete Polish mobile locale coverage by Dragonk in [web-apps#199](https://github.com/Euro-Office/web-apps/pull/199)
* sdkjs: ci: sync workflows from organization templates by eo-robot in [sdkjs#113](https://github.com/Euro-Office/sdkjs/pull/113)
* sdkjs: chore(deps): update dependency terser to v5.51.2 by renovate[bot] in [sdkjs#73](https://github.com/Euro-Office/sdkjs/pull/73)
* sdkjs: chore(deps): update actions/checkout action to v7 by renovate[bot] in [sdkjs#100](https://github.com/Euro-Office/sdkjs/pull/100)
* sdkjs: chore(deps): update dependency python to 3.15 by renovate[bot] in [sdkjs#111](https://github.com/Euro-Office/sdkjs/pull/111)
* core-fonts: ci: sync workflows from organization templates by eo-robot in [core-fonts#8](https://github.com/Euro-Office/core-fonts/pull/8)
* core: ci: sync workflows from organization templates by eo-robot in [core#163](https://github.com/Euro-Office/core/pull/163)
* core: ci(codeql): scan this repository instead of upstream by juliusknorr in [core#162](https://github.com/Euro-Office/core/pull/162)
* document-server-integration: ci: sync workflows from organization templates by eo-robot in [document-server-integration#17](https://github.com/Euro-Office/document-server-integration/pull/17)
* document-server-integration: ci: sync workflows from organization templates by eo-robot in [document-server-integration#18](https://github.com/Euro-Office/document-server-integration/pull/18)
* dictionaries: i18n(da): update the Danish spelling dictionary to Stavekontrolden 2.9.101 by bargib in [dictionaries#9](https://github.com/Euro-Office/dictionaries/pull/9)
* dictionaries: ci: sync workflows from organization templates by eo-robot in [dictionaries#11](https://github.com/Euro-Office/dictionaries/pull/11)
* document-templates: ci: sync workflows from organization templates by eo-robot in [document-templates#9](https://github.com/Euro-Office/document-templates/pull/9)
* document-server-package: ci: sync workflows from organization templates by eo-robot in [document-server-package#18](https://github.com/Euro-Office/document-server-package/pull/18)
* sdkjs-forms: ci: sync workflows from organization templates by eo-robot in [sdkjs-forms#7](https://github.com/Euro-Office/sdkjs-forms/pull/7)
* document-formats: ci: sync workflows from organization templates by eo-robot in [document-formats#8](https://github.com/Euro-Office/document-formats/pull/8)

### Compare to v9.3.5

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/14a424804f52...7294d4650da6>
* server: <https://github.com/Euro-Office/server/compare/56bc9d4ae5ff...044184a530ef>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/d8fabf59cbc6...ce0ba4954581>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/0cde84e8dbfb...40d9b7780f11>
* core-fonts: <https://github.com/Euro-Office/core-fonts/compare/2de90688e07e...9cd64d6eedc7>
* core: <https://github.com/Euro-Office/core/compare/5a33ce6c4a63...a4a1ba1e9c8e>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/f7cd03c026f6...d88f09562d0f>
* dictionaries: <https://github.com/Euro-Office/dictionaries/compare/011baa088d60...0020f5ed5174>
* document-templates: <https://github.com/Euro-Office/document-templates/compare/6fc434d77916...40cc88d509ba>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/84907ab05ebc...c695b1b421ee>
* sdkjs-forms: <https://github.com/Euro-Office/sdkjs-forms/compare/e7859d1d421f...5c2f5a010dae>
* document-formats: <https://github.com/Euro-Office/document-formats/compare/46995828084d...f6cef0b2977a>

## v9.3.6-rc.1

### Features

* DocumentServer: develop: raise upload limits to 500 MB in dev setups by juliusknorr in [DocumentServer#420](https://github.com/Euro-Office/DocumentServer/pull/420)
* DocumentServer: add nextcloud release workflow, put nextcloud office ssh push into separate step by rikled in [DocumentServer#421](https://github.com/Euro-Office/DocumentServer/pull/421)
* web-apps: about: show build commits and Euro-Office legal notice by juliusknorr in [web-apps#332](https://github.com/Euro-Office/web-apps/pull/332)

### Bug fixes

* DocumentServer: Command for starting example server shown in web view by rikled in [DocumentServer#294](https://github.com/Euro-Office/DocumentServer/pull/294)
* DocumentServer: docker: sync example app JWT config with document server by rikled in [DocumentServer#397](https://github.com/Euro-Office/DocumentServer/pull/397)
* DocumentServer: docker: stop postgres before committing the standalone image layer by belst in [DocumentServer#427](https://github.com/Euro-Office/DocumentServer/pull/427)
* web-apps: Fixing support and help URLs by Aiiaiiio in [web-apps#335](https://github.com/Euro-Office/web-apps/pull/335)
* web-apps: common: draw svgicon button icons again by bargib in [web-apps#321](https://github.com/Euro-Office/web-apps/pull/321)
* web-apps: collapse empty icon svgs inflating language menus (#165) by moodyjmz in [web-apps#167](https://github.com/Euro-Office/web-apps/pull/167)
* web-apps: de-mobile: keep documents editable on mobile with forceView=false by jpxd in [web-apps#336](https://github.com/Euro-Office/web-apps/pull/336)
* web-apps: l10n: the diagram viewer in Danish by bargib in [web-apps#328](https://github.com/Euro-Office/web-apps/pull/328)
* web-apps: theme: hide the accent strip during the slideshow by bargib in [web-apps#346](https://github.com/Euro-Office/web-apps/pull/346)
* core: linux: stop libgraphics and PdfFile from exporting bundled third-party symbols by rikled in [core#164](https://github.com/Euro-Office/core/pull/164)
* core: odf: avoid crash on custom shape with empty formula by juliusknorr in [core#161](https://github.com/Euro-Office/core/pull/161)

### Other changes

* DocumentServer: chore: version bump to 9.3.5 by DmySyz in [DocumentServer#412](https://github.com/Euro-Office/DocumentServer/pull/412)
* DocumentServer: Update README.md by ervee in [DocumentServer#418](https://github.com/Euro-Office/DocumentServer/pull/418)
* DocumentServer: docs(AGENTS.md): Add note about copyright and licenses by juliusknorr in [DocumentServer#380](https://github.com/Euro-Office/DocumentServer/pull/380)
* DocumentServer: build: pass build commits to web-apps for the About dialog by juliusknorr in [DocumentServer#419](https://github.com/Euro-Office/DocumentServer/pull/419)
* DocumentServer: ci: sync workflows from organization templates by eo-robot in [DocumentServer#423](https://github.com/Euro-Office/DocumentServer/pull/423)
* DocumentServer: docs: add install section by juliusknorr in [DocumentServer#426](https://github.com/Euro-Office/DocumentServer/pull/426)
* DocumentServer: chore(deps): update docker/bake-action action to v7 by renovate[bot] in [DocumentServer#194](https://github.com/Euro-Office/DocumentServer/pull/194)
* DocumentServer: ci: keep :latest for stable tags, add test build outputs by juliusknorr in [DocumentServer#431](https://github.com/Euro-Office/DocumentServer/pull/431)
* DocumentServer: ci: drop vX.Y.Z+N rebuild tags by juliusknorr in [DocumentServer#406](https://github.com/Euro-Office/DocumentServer/pull/406)
* DocumentServer: ci: share the clone cache between hosted and self-hosted runners by juliusknorr in [DocumentServer#435](https://github.com/Euro-Office/DocumentServer/pull/435)
* server: ci: sync workflows from organization templates by eo-robot in [server#55](https://github.com/Euro-Office/server/pull/55)
* server: ci: sync workflows from organization templates by eo-robot in [server#56](https://github.com/Euro-Office/server/pull/56)
* web-apps: chore(deps): update dependency python to 3.15 by renovate[bot] in [web-apps#326](https://github.com/Euro-Office/web-apps/pull/326)
* web-apps: ci: sync workflows from organization templates by eo-robot in [web-apps#337](https://github.com/Euro-Office/web-apps/pull/337)
* web-apps: ci: sync workflows from organization templates by eo-robot in [web-apps#338](https://github.com/Euro-Office/web-apps/pull/338)
* web-apps: chore(deps): update github/codeql-action action to v4.39.0 by renovate[bot] in [web-apps#341](https://github.com/Euro-Office/web-apps/pull/341)
* web-apps: chore(deps): update dependency webpack to v5.112.0 by renovate[bot] in [web-apps#342](https://github.com/Euro-Office/web-apps/pull/342)
* web-apps: chore(l10n): update translations by hosted-weblate[bot] in [web-apps#318](https://github.com/Euro-Office/web-apps/pull/318)
* web-apps: chore(l10n): update translations by hosted-weblate[bot] in [web-apps#344](https://github.com/Euro-Office/web-apps/pull/344)
* web-apps: test(i18n): add generic locale parity validation by Dragonk in [web-apps#198](https://github.com/Euro-Office/web-apps/pull/198)
* web-apps: chore(pl): complete Polish desktop locale coverage by Dragonk in [web-apps#200](https://github.com/Euro-Office/web-apps/pull/200)
* web-apps: chore(pl): complete Polish mobile locale coverage by Dragonk in [web-apps#199](https://github.com/Euro-Office/web-apps/pull/199)
* sdkjs: ci: sync workflows from organization templates by eo-robot in [sdkjs#113](https://github.com/Euro-Office/sdkjs/pull/113)
* sdkjs: chore(deps): update dependency terser to v5.51.2 by renovate[bot] in [sdkjs#73](https://github.com/Euro-Office/sdkjs/pull/73)
* sdkjs: chore(deps): update actions/checkout action to v7 by renovate[bot] in [sdkjs#100](https://github.com/Euro-Office/sdkjs/pull/100)
* sdkjs: chore(deps): update dependency python to 3.15 by renovate[bot] in [sdkjs#111](https://github.com/Euro-Office/sdkjs/pull/111)
* core-fonts: ci: sync workflows from organization templates by eo-robot in [core-fonts#8](https://github.com/Euro-Office/core-fonts/pull/8)
* core: ci: sync workflows from organization templates by eo-robot in [core#163](https://github.com/Euro-Office/core/pull/163)
* core: ci(codeql): scan this repository instead of upstream by juliusknorr in [core#162](https://github.com/Euro-Office/core/pull/162)
* document-server-integration: ci: sync workflows from organization templates by eo-robot in [document-server-integration#17](https://github.com/Euro-Office/document-server-integration/pull/17)
* document-server-integration: ci: sync workflows from organization templates by eo-robot in [document-server-integration#18](https://github.com/Euro-Office/document-server-integration/pull/18)
* dictionaries: i18n(da): update the Danish spelling dictionary to Stavekontrolden 2.9.101 by bargib in [dictionaries#9](https://github.com/Euro-Office/dictionaries/pull/9)
* dictionaries: ci: sync workflows from organization templates by eo-robot in [dictionaries#11](https://github.com/Euro-Office/dictionaries/pull/11)
* document-templates: ci: sync workflows from organization templates by eo-robot in [document-templates#9](https://github.com/Euro-Office/document-templates/pull/9)
* document-server-package: ci: sync workflows from organization templates by eo-robot in [document-server-package#18](https://github.com/Euro-Office/document-server-package/pull/18)
* sdkjs-forms: ci: sync workflows from organization templates by eo-robot in [sdkjs-forms#7](https://github.com/Euro-Office/sdkjs-forms/pull/7)
* document-formats: ci: sync workflows from organization templates by eo-robot in [document-formats#8](https://github.com/Euro-Office/document-formats/pull/8)

### Compare to v9.3.5

* DocumentServer: <https://github.com/Euro-Office/DocumentServer/compare/14a424804f52...8eb356ea8074>
* server: <https://github.com/Euro-Office/server/compare/56bc9d4ae5ff...044184a530ef>
* web-apps: <https://github.com/Euro-Office/web-apps/compare/d8fabf59cbc6...ce0ba4954581>
* sdkjs: <https://github.com/Euro-Office/sdkjs/compare/0cde84e8dbfb...40d9b7780f11>
* core-fonts: <https://github.com/Euro-Office/core-fonts/compare/2de90688e07e...9cd64d6eedc7>
* core: <https://github.com/Euro-Office/core/compare/5a33ce6c4a63...a4a1ba1e9c8e>
* document-server-integration: <https://github.com/Euro-Office/document-server-integration/compare/f7cd03c026f6...d88f09562d0f>
* dictionaries: <https://github.com/Euro-Office/dictionaries/compare/011baa088d60...0020f5ed5174>
* document-templates: <https://github.com/Euro-Office/document-templates/compare/6fc434d77916...40cc88d509ba>
* document-server-package: <https://github.com/Euro-Office/document-server-package/compare/84907ab05ebc...c695b1b421ee>
* sdkjs-forms: <https://github.com/Euro-Office/sdkjs-forms/compare/e7859d1d421f...5c2f5a010dae>
* document-formats: <https://github.com/Euro-Office/document-formats/compare/46995828084d...f6cef0b2977a>
