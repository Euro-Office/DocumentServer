# Euro-Office Document Server

Docker image where we are experimenting with building the Euro-Office Document Server.

Before starting, make sure Docker and your build user are set up: [Build Requisites](./BUILD_REQUISITES.md).

## Building the Image

First, clone the repositories for the core-fonts, sdkjs, web-apps, and server components:

```sh
git clone --recurse-submodules https://github.com/Euro-Office/DocumentServer.git
```

If the repo was cloned without --recurse-submodules, initialize and download the submodules with:
```sh
git submodule update --init --recursive
```

Then, you can build the full image by running:

```sh
cd DocumentServer/build
docker buildx bake
```

or the development image with:

```sh
cd DocumentServer/build
docker buildx bake develop
```

If you only want to build one of the components, you can specify the respective target:

```sh
docker buildx bake TARGET
```

### Using an alternate BuildKit cache directory

By default, local BuildKit caches are stored under `./.docker-cache/`.  
Full builds can require more than 20 GB of cache space, so you can override the cache root using the `CACHE_ROOT` environment variable:

```sh
cd DocumentServer/build
CACHE_ROOT=/path/with/enough/space docker buildx bake
```

The same option can be used when building a specific target:

```sh
CACHE_ROOT=/path/with/enough/space docker buildx bake develop
```

`CACHE_ROOT` should be an absolute path on a filesystem with sufficient
available space.

### Prebuilt core

Core CI publishes its build output for every commit on main and for pull
requests from branches of the core repository that are up to date with their
base. To use it instead of building core:

```sh
cd DocumentServer/build
CORE_PREBUILT=$(./fetch-core.sh) CORE_WASM_PREBUILT=$(./fetch-core-wasm.sh) docker buildx bake
```

`fetch-core.sh` downloads the package for the `core` checkout, and
`fetch-core-wasm.sh` the editors' WebAssembly modules. Each prints nothing,
and the bake builds that part of core, when there is no package or `core` has
local changes.

## Running the Container

After building the image, you can run it with a simple `docker run`.

### Boolean environment variables

Boolean settings such as `JWT_ENABLED`, `WOPI_ENABLED` or `EXAMPLE_ENABLED` accept, case-insensitively and with surrounding whitespace ignored:

* `true`, `yes`, `y`, `on`, `1` for true
* `false`, `no`, `n`, `off`, `0` for false

An empty value uses the default. Any other value is rejected for `JWT_ENABLED`, `JWT_ENABLED_INBOX` and `JWT_ENABLED_OUTBOX`: the container refuses to start rather than guess whether to authenticate. The same applies to `REDIS_SERVER_TLS` and `REDIS_SENTINEL_TLS`, so a typo cannot turn Redis TLS off. For all other flags it is logged as a warning and the default applies.

### Graceful shutdown

On `SIGTERM` or `SIGINT` (for example `docker stop` or `docker compose down`), the
standalone entrypoint first asks the document server to save and close open
documents by calling `PUT /internal/cluster/inactive` on `http://localhost:8000`
with `curl -fsS` (the same request `documentserver-prepare4shutdown.sh` makes,
but its result is checked), then stops `supervisord` and the bundled services.
If the drain request fails, the entrypoint logs a warning and still stops the
services.

The server waits at least 30 seconds before it reports the drain complete, so the
default 10 second Docker stop timeout kills the container before the drain
finishes. Give the container more time, for example:

```sh
docker stop -t 120 <container>
```

or in Compose:

```yaml
services:
  documentserver:
    stop_grace_period: 120s
```

With open documents or pending saves the drain can take longer; increase the
timeout if needed. Keep the storage behind the document server (for example
Nextcloud) reachable until the container has stopped, so the save callbacks can
still complete.

### Periodic saving of open documents

By default the server keeps unsaved changes in memory until all editors close a
document. Set `AUTO_ASSEMBLY_ENABLED=true` to periodically save open documents as
well, which limits what a crash or `SIGKILL` can lose to one interval:

```sh
docker run ... -e AUTO_ASSEMBLY_ENABLED=true -e AUTO_ASSEMBLY_INTERVAL=5m ghcr.io/euro-office/documentserver:latest
```

`AUTO_ASSEMBLY_INTERVAL` uses the server's duration format; the server default
is `5m`. Leaving the variables unset keeps the server default
(`autoAssembly.enable` is `false`).

### Microsoft core fonts

The image ships the `ttf-mscorefonts-installer` package but not the fonts it downloads. The [Microsoft core fonts EULA](https://corefonts.sourceforge.net/eula.htm) does not allow redistributing them in a published image, and accepting it at build time would bind everyone who pulls the image to a license they never saw. Set `ACCEPT_MSCOREFONTS_EULA=true` to accept it per container instead:

```sh
docker run -d -p 8080:80 -e ACCEPT_MSCOREFONTS_EULA=true ghcr.io/euro-office/documentserver:latest
```

On the first start with the flag set, the container downloads Arial, Times New Roman, Courier New and the other core fonts, and the startup AllFonts generation (`GENERATE_FONTS`, true by default) picks them up in the same boot. Without the flag, documents fall back to substitute fonts.

If the docker build stockes because of broken content in cache, for example with error:
```sh
> Skipping ICU (done already).
> Skipping OpenSSL (done already).
> cannot change to '/build-cache1/third_party/workdir/icu/icu': No such file or directory
```
pruning the docker build cache might help:
```sh
docker buildx prune -a
```

## Building packages

Packages are built inside Docker using a multi-stage build. The `packages` stage
extends the `finalubuntu` image (or a custom base via `PACKAGE_BASE`), then runs
`build/scripts/build-packages.sh` which invokes the upstream `document-server-package`
Makefile to produce `.deb` and `.rpm` packages.

The version is read from the `VERSION` file at the repo root. An optional
`BUILD_NUMBER` (defaults to `0`) is appended to the package version string (e.g.
`9.2.1-0`).

### Basic build

```sh
cd DocumentServer/build
docker buildx bake packages
```

Packages are written to `build/deploy/packages/`.

### Custom version or build number

```sh
docker buildx bake packages --set PRODUCT_VERSION=9.3.1 BUILD_NUMBER=42
```

### Build from a pre-built base image

By default the `packages` stage rebuilds on top of `finalubuntu`. If you have
already built and tagged the final image locally you can skip rebuilding it:

```sh
docker buildx bake packages --set PACKAGE_BASE=euro-office/documentserver:latest
```


### Testing packages with Vagrant

Vagrant VMs are available to install and smoke-test the produced packages on real
OS environments. The packages in `deploy/packages/` are automatically shared into
each VM.

```sh
cd build

# Bring up all VMs (Ubuntu 24.04, Debian 12, Rocky Linux 9)
make vagrant-up

# Or bring up a single VM
make vagrant-up-ubuntu
make vagrant-up-debian
make vagrant-up-rocky

# SSH into a VM
make vagrant-ssh VM=ubuntu2404

# Destroy all VMs
make vagrant-destroy
```

## Tagging a release

The `scripts/tag_release.sh` script tags the main repo and all submodules. The
version is read from the `VERSION` file at the repo root. `vX.Y.Z` is a stable
release, `vX.Y.Z-ID` a pre-release. There are no rebuild tags: a broken release
gets a new patch version.

```sh
../scripts/tag_release.sh --dry-run     # → v9.3.1
../scripts/tag_release.sh -p rc.1       # → v9.3.1-rc.1
../scripts/tag_release.sh --push        # create and push tags to remotes
```
