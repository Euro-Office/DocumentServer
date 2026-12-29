# SPDX-License-Identifier: AGPL-3.0-only
# SPDX-FileCopyrightText: Euro-Office contributors

# ==============================================================================
# MODULE DOCKERFILE
# This file is not meant to be built standalone. It is consumed by the 
# docker-bake.hcl files in the parent monorepos.
#
# REQUIRED CONTEXTS:
# - bundle: bundled builds 
# ==============================================================================

#### PACKAGE ####

FROM ubuntu:24.04 AS package

    ARG COMPANY_NAME
    ARG COMPANY_NAME_LOW
    ARG PRODUCT_NAME
    ARG BRANDING_DIR
    ARG PRODUCT_VERSION
    ARG BUILD_NUMBER=0
    ARG BUILD_COMMITS
    ARG OUT_BASE="/build/package/out"
    ARG BUNDLE_BASE="/build/bundle"
    ARG OUT_DIR="${BUNDLE_BASE}/${COMPANY_NAME_LOW}/documentserver"
    ARG EXAMPLE_OUT="${BUNDLE_BASE}/${COMPANY_NAME_LOW}/documentserver-example"
    # Avoid interactive prompts during package install
    ARG DEBIAN_FRONTEND=noninteractive

    ENV PRODUCT_VERSION=${PRODUCT_VERSION}
    ENV COMPANY_NAME=${COMPANY_NAME}
    ENV PRODUCT_NAME=${PRODUCT_NAME}
    ENV BUILD_NUMBER=${BUILD_NUMBER}
    ENV OUT_BASE=${OUT_BASE}
    ENV BUNDLE_BASE=${BUNDLE_BASE}
    ENV OUT_DIR=${OUT_DIR}
    ENV EXAMPLE_OUT=${EXAMPLE_OUT}

    # apt doesn't retry a 404 or a size mismatch, which a mirror server that
    # lags behind the index gives for a while: try again on a fresh index
    RUN for attempt in 1 2 3 4 5; do \
            apt-get update && \
            apt-get install -yq --no-install-recommends \
                devscripts dpkg-dev build-essential fakeroot debhelper \
                rpm m4 curl ca-certificates gnupg symlinks && \
            curl -fsSL https://deb.nodesource.com/setup_26.x | bash - && \
            apt-get install -yq --no-install-recommends nodejs && \
            npm install -g @yao-pkg/pkg && \
            break; \
            [ "$attempt" -lt 5 ] || exit 1; \
            sleep 60; \
        done && \
        rm -rf /var/lib/apt/lists/*

    #Build files
    COPY --from=bundle /build/documentserver ${OUT_DIR}/
    COPY --from=bundle /build/documentserver-example ${EXAMPLE_OUT}/

    # Upstream packaging repo
    COPY document-server-package/ /document-server-package/

    # Modification records of this repository and the sibling submodules, combined
    # into the packages' MODIFICATIONS.txt (document-server-package combine-modifications.sh)
    COPY MODIFICATIONS.txt             /src/
    COPY core/MODIFICATIONS.txt        /src/core/
    COPY sdkjs/MODIFICATIONS.txt       /src/sdkjs/
    COPY web-apps/MODIFICATIONS.txt    /src/web-apps/
    COPY server/MODIFICATIONS.txt      /src/server/
    COPY sdkjs-forms/MODIFICATIONS.txt /src/sdkjs-forms/
    # Third-party lists and licence texts (3rd-Party.txt, license/<repo>/)
    COPY core/3DPARTY.md               /src/core/
    COPY core/LICENSES/                /src/core/LICENSES/
    COPY web-apps/3DPARTY.md           /src/web-apps/
    COPY web-apps/LICENSES/            /src/web-apps/LICENSES/
    COPY sdkjs/3DPARTY.md              /src/sdkjs/
    COPY sdkjs/LICENSES/               /src/sdkjs/LICENSES/

    ### Branding
    COPY --from=brand-icons /[d]ocument-server-package /document-server-package/

    RUN cd document-server-package && \
        mkdir -p ${OUT_BASE} && \
        ln -s ${BUNDLE_BASE} ${OUT_BASE}/linux_64  && \
        ln -s ${BUNDLE_BASE} ${OUT_BASE}/linux_arm64 && \
        make deb rpm \
            BRANDING_DIR="." \
            BUILD_OUTPUT_DIR="${OUT_BASE}" \
            PRODUCT_VERSION="${PRODUCT_VERSION}" \
            BUILD_NUMBER="${BUILD_NUMBER}" \
            BUILD_COMMITS="${BUILD_COMMITS}" \
            SOURCE_ROOT=/src

    RUN mkdir -p /packages && \
        find /document-server-package/deb          -name "*.deb" -exec cp -v {} /packages/ \;  && \
        find /document-server-package/deb          -name "*.ddeb" -exec cp -v {} /packages/ \;  && \
        find /document-server-package/rpm/builddir -name "*.rpm" -exec cp -v {} /packages/ \;

#### PACKAGES OUTPUT ####
# Scratch stage so `docker build --target packages -o <dir>` extracts only
# the finished .deb and .rpm files, plus the .ddeb with the core symbols.
FROM scratch AS packages
    COPY --from=package /packages/ /