# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors

SHELL := /bin/bash

all: web-apps sdkjs core server #core/wasm


# ARM64 platform accommodations
IS_ARM64      := $(filter aarch64,$(shell uname -m))
PKG_TARGET    := linux-$(if $(IS_ARM64),arm64,x64)
CORE_FLAGS    := -DCMAKE_BUILD_TYPE=Debug -DCMAKE_CXX_FLAGS_DEBUG="-g -O0" -DCMAKE_C_FLAGS_DEBUG="-g -O0"
SERVER_FLAGS  :=
SDKJS_FLAGS   := SDK_SOURCE_MAPS=1
WEBAPPS_FLAGS :=

# Editors only open documents if their version equals the server's. The image sets this
# variable and the server reads it when it starts, so don't override it for a single build.
PRODUCT_VERSION ?= $(shell cat $(EO_DEV)/VERSION)

# "DocumentServer=<sha> web-apps=<sha> ..." for the About dialog, read from the mounted checkout
ifndef BUILD_COMMITS
BUILD_COMMITS := $(shell cd $(EO_DEV) && export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0='*' && \
	HEAD=$$(git rev-parse HEAD 2>/dev/null) && echo "DocumentServer=$$HEAD $$(git submodule foreach --quiet 'echo $$name=$$(git rev-parse HEAD)')")
endif
export BUILD_COMMITS

CHECK_WEBAPPS_DEPS = @test -d $(EO_DEV)/web-apps/build/node_modules || { echo "Run 'make web-apps' first to install dependencies"; exit 1; }

# Dev-friendly cache flush: regenerate nginx cache tag and reload, without
# the production-only api.js.tpl copy and ds:ds chown from the upstream script.
define FLUSH_CACHE
	@HASH=$$(date +'%Y.%m.%d-%H%M' | openssl md5 | awk '{print $$2}'); \
	echo "set \$$cache_tag \"$$HASH\";" > /etc/nginx/includes/ds-cache.conf; \
	service nginx reload
endef

sdkjs:    DEBUG_FLAGS = $(SDKJS_FLAGS)


web-apps: DEBUG_FLAGS = $(WEBAPPS_FLAGS)

core/%:   DEBUG_FLAGS = $(CORE_FLAGS)
core:     DEBUG_FLAGS = $(CORE_FLAGS)

server/%: DEBUG_FLAGS = $(SERVER_FLAGS)
server:   DEBUG_FLAGS = $(SERVER_FLAGS)


# The flags will only be populated if DEBUG=1 is passed
ifeq ($(DEBUG), 1)
    CFLAGS += $(DEBUG_FLAGS)
endif


## -----------------
## WEB-APPS BUILD
## -----------------

web-apps:
	@echo "Building web-apps"
	cd $(EO_DEV)/web-apps/translation && \
	python3 merge_and_check.py && \
	cd $(EO_DEV)/web-apps/build && \
	npm ci && \
	BUILD_ROOT=$(EO_ROOT) PRODUCT_VERSION=$(PRODUCT_VERSION) THEME=euro-office \
	node scripts/build-pipeline.js
	$(FLUSH_CACHE)

web-apps-dev:
	$(CHECK_WEBAPPS_DEPS)
	cd $(EO_DEV)/web-apps/translation && \
	python3 merge_and_check.py && \
	cd $(EO_DEV)/web-apps/build && \
	BUILD_ROOT=$(EO_ROOT) PRODUCT_VERSION=$(PRODUCT_VERSION) THEME=euro-office \
	node scripts/build-pipeline.js
	$(FLUSH_CACHE)

## -----------------
## SDKJS BUILD
## -----------------

SDKJS_OUT := /tmp/sdkjs-build
SDKJS_ENV  = SDK_ADDONS=$(EO_DEV)/sdkjs-forms PRODUCT_VERSION=$(PRODUCT_VERSION) $(CFLAGS)

# Builds next to the deployed tree and copies over it: `npm run build` deletes the
# deployed sdkjs folder first, with generated files (AllFonts.js, theme images) the build does not make.
# One editor at a time, all four at once ran out of memory with 6 GB.
sdkjs:
	@echo "Building sdkjs with flags $(CFLAGS)"
	rm -rf $(SDKJS_OUT)
	cd $(EO_DEV)/sdkjs/build && \
	npm ci && \
	export BUILD_ROOT=$(SDKJS_OUT) $(SDKJS_ENV) && \
	node scripts/deploy-assets.cjs && \
	for editor in word cell slide visio; do npm run build:$$editor || exit 1; done
	chown -R --reference=$(EO_ROOT)/sdkjs $(SDKJS_OUT)/sdkjs
	cp -a $(SDKJS_OUT)/sdkjs/. $(EO_ROOT)/sdkjs/
	# x2t only writes its script caches when they are missing
	find $(EO_ROOT)/sdkjs -name sdk-all.cache -delete
	/usr/bin/documentserver-generate-allfonts.sh
	$(FLUSH_CACHE)

## -----------------
## UNBUNDLED EDITORS
## -----------------

SOURCE_CONF := /etc/nginx/includes/ds-00-source.conf

.PHONY: front-dev front-prod

# Serve web-apps and sdkjs from the source tree, a browser reload shows an edit
front-dev:
	$(CHECK_WEBAPPS_DEPS)
	cd $(EO_DEV)/sdkjs/build && \
	npm ci && \
	env -u BUILD_ROOT $(SDKJS_ENV) npm run develop
	cd $(EO_DEV)/web-apps/build && \
	node -e 'import("./theme.config.mjs").then(t => Object.entries(t.themeDefines()).forEach(([k, v]) => console.log("var " + k + " = " + v + ";")))' > /tmp/build-defines.js
	sed 's|@EO_ROOT@|$(EO_ROOT)|' $(EO_DEV)/develop/setup/ds-00-source.conf > $(SOURCE_CONF)
	nginx -t || { rm -f $(SOURCE_CONF); exit 1; }
	service nginx reload

# Back to the bundled editors
front-prod:
	rm -f $(SOURCE_CONF)
	$(FLUSH_CACHE)

## -----------------
## CORE BUILD
## -----------------

BUILD_FLAGS     := -DEO_CORE_OUTPUT_DIR=$(EO_ROOT)/server/FileConverter/bin -DEO_CORE_TOOLS_DIR=$(EO_ROOT)/server/tools -DEO_CORE_3RD_PARTY_DIR=/build/3rdParty

define build_core
	@echo "Building $(1) with flags $(CFLAGS)"
	mkdir -p $(1)
	cd $(1) && \
	cmake -GNinja $(BUILD_FLAGS) $(CFLAGS) $(2) && \
	cmake --build .
endef


.PHONY: core

core:
	$(call build_core,/build/core,$(EO_DEV)/core)

core/allfontsgen:
	$(call build_core,/build/allfontsgen,$(EO_DEV)/core/DesktopEditor/AllFontsGen)

core/allthemesgen:
	$(call build_core,/build/allthemesgen,$(EO_DEV)/core/DesktopEditor/allthemesgen)

core/pluginsmanager:
	$(call build_core,/build/pluginsmanager,$(EO_DEV)/core/DesktopEditor/pluginsmanager)

core/x2t:
	$(call build_core,/build/x2t,$(EO_DEV)/core/X2tConverter/build/cmake)

core/docbuilder:
	$(call build_core,/build/docbuilder,$(EO_DEV)/core/DesktopEditor/doctrenderer/app_builder)


## -----------------
## CORE WASM BUILD
## -----------------

define build_wasm
	@echo "Building $(1) with flags $(CFLAGS)"
	mkdir -p $(1)
	cd $(1) && \
	source /opt/emsdk/emsdk_env.sh && \
	emcmake cmake -DEO_CORE_3RD_PARTY_DIR=/build/wasm/3rdParty -DEO_CORE_OUTPUT_DIR=$(2) $(3) && \
	cmake --build .
endef

build-font:
	$(call build_wasm,/build/wasm/font,$(EO_DEV)/sdkjs/common,$(EO_DEV)/core/DesktopEditor/fontengine/js)

build-spell:
	$(call build_wasm,/build/wasm/spell,$(EO_DEV)/sdkjs/common,$(EO_DEV)/core/Common/3dParty/hunspell)

build-zlib:
	$(call build_wasm,/build/wasm/zlib,$(EO_DEV)/sdkjs/common,$(EO_DEV)/core/OfficeUtils/js)

build-hash:
	$(call build_wasm,/build/wasm/hash,$(EO_DEV)/sdkjs/common,$(EO_DEV)/core/DesktopEditor/xmlsec/src/wasm/hash)

build-draw:
	$(call build_wasm,/build/wasm/draw,$(EO_DEV)/sdkjs/pdf/src,$(EO_DEV)/core/DesktopEditor/graphics/pro/js)

build-oform:
	$(call build_wasm,/build/wasm/oform,$(EO_DEV)/core/DesktopEditor/xmlsec/src/wasm/oform_plugin/module/deploy,$(EO_DEV)/core/DesktopEditor/xmlsec/src/wasm/oform_plugin/module)

core/wasm/font: build-font
	@$(MAKE) sdkjs

core/wasm/spell: build-spell
	@$(MAKE) sdkjs

core/wasm/zlib: build-zlib
	@$(MAKE) sdkjs

core/wasm/hash: build-hash
	@$(MAKE) sdkjs

core/wasm/draw: build-draw
	@$(MAKE) sdkjs

core/wasm/oform: build-oform

core/wasm: build-font build-spell build-zlib build-hash build-draw
	@echo "All WASM modules built. Running sdkjs..."
	@$(MAKE) sdkjs

## -----------------
## SERVER BUILD
## -----------------

# $(4): extra pkg flags. No --options for the converter, its workers fail with them
define build_server
	@echo "Building $(1) with flags $(CFLAGS)"
	cd $(1) && \
	npm install --no-save && \
	pkg . -t $(PKG_TARGET) $(4) $(CFLAGS) -o $(2) && \
	supervisorctl restart $(3)
endef


server: server/common server/docservice server/converter server/metrics server/adminp

# Current server sources read PRODUCT_VERSION themselves, only older ones have a quoted version to replace
server/common:
	cd $(EO_DEV)/server/Common && \
	npm install --no-save && \
	sed "s|\(const buildVersion = \)'.*|\1'$(PRODUCT_VERSION)';|" -i sources/commondefines.js

server/docservice: server/common
	$(call build_server,$(EO_DEV)/server/DocService,${EO_ROOT}/server/DocService/docservice, docservice,--options max_old_space_size=4096)

server/converter: server/common
	$(call build_server,$(EO_DEV)/server/FileConverter,${EO_ROOT}/server/FileConverter/converter, converter)

server/metrics: server/common
	$(call build_server,$(EO_DEV)/server/Metrics,${EO_ROOT}/server/Metrics/metrics, metrics)

server/adminp: server/common server/adminp/cli server/adminp/srv

server/adminp/srv: server/common
	$(call build_server,$(EO_DEV)/server/AdminPanel/server,${EO_ROOT}/server/AdminPanel/server/adminpanel, adminpanel)

server/adminp/cli: server/common
	@echo "Building server/adminpanel/client with flags $(CFLAGS)"
	cd $(EO_DEV)/server/AdminPanel/client && \
	npm install --no-save && \
	BUILD_ROOT=$(EO_ROOT)/server/AdminPanel/client npm run build $(CFLAGS)
