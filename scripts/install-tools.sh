#!/usr/bin/env bash
#
# install-tools.sh
#
# Installs/downloads pinned external tools and writes resolved version
# strings to tools/versions.txt for later verification by build.sh Stage 1.
#
# Pin literals:
#   STRUCTURIZR_VERSION   the structurizr.war release tag (the Playwright
#                         variant is required for V3's SVG export)
#   CMARK_GFM_TAG         git tag in github/cmark-gfm to build from source
#   JDK_MAJOR             required major version of the JDK
#   RUBY_MAJOR            required major version of Ruby
#   DOCKER_MAJOR_MIN      minimum Docker Engine major version
#
# Idempotent: re-running re-validates the existing installs.

set -euo pipefail

readonly STRUCTURIZR_VERSION="2026.04.19"
readonly CMARK_GFM_TAG="0.29.0.gfm.13"
readonly JDK_MAJOR="21"
readonly RUBY_MAJOR="3"
readonly DOCKER_MAJOR_MIN="20"

readonly REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly TOOLS_DIR="$REPO_ROOT/tools"
readonly VERSIONS_FILE="$TOOLS_DIR/versions.txt"
readonly CHECKSUMS_FILE="$TOOLS_DIR/checksums.txt"
readonly STRUCTURIZR_WAR="$TOOLS_DIR/structurizr.war"
readonly STRUCTURIZR_URL="https://download.structurizr.com/structurizr-${STRUCTURIZR_VERSION}-playwright.war"
readonly CMARK_SRC_DIR="$TOOLS_DIR/cmark-gfm-src"
readonly CMARK_PREFIX="$TOOLS_DIR/cmark-prefix"
readonly CMARK_BIN_DIR="$TOOLS_DIR/bin"
readonly CMARK_BIN="$CMARK_BIN_DIR/cmark-gfm"

err()  { printf 'install-tools: ERROR: %s\n' "$*" >&2; }
info() { printf 'install-tools: %s\n' "$*"; }

require_cmd() {
    command -v "$1" >/dev/null 2>&1 || { err "required command not found: $1"; exit 1; }
}

mkdir -p "$TOOLS_DIR" "$CMARK_BIN_DIR"

# ---- 1. Verify host prerequisites ---------------------------------------

info "verifying host prerequisites"
require_cmd java
require_cmd ruby
require_cmd bundle
require_cmd docker
require_cmd cmake
require_cmd cc
require_cmd git
require_cmd curl
require_cmd sha256sum

JAVA_VERSION_LINE=$(java --version 2>&1 | head -1)
JAVA_MAJOR=$(printf '%s' "$JAVA_VERSION_LINE" | awk '{print $2}' | cut -d. -f1)
[ "$JAVA_MAJOR" = "$JDK_MAJOR" ] || {
    err "JDK major version pin is $JDK_MAJOR; java reports '$JAVA_VERSION_LINE'"
    exit 1
}

RUBY_VERSION_LINE=$(ruby --version 2>&1)
RUBY_MAJOR_ACTUAL=$(printf '%s' "$RUBY_VERSION_LINE" | awk '{print $2}' | cut -d. -f1)
[ "$RUBY_MAJOR_ACTUAL" = "$RUBY_MAJOR" ] || {
    err "Ruby major version pin is $RUBY_MAJOR; ruby reports '$RUBY_VERSION_LINE'"
    exit 1
}

DOCKER_VERSION_LINE=$(docker --version 2>&1)
DOCKER_MAJOR_ACTUAL=$(printf '%s' "$DOCKER_VERSION_LINE" | awk '{print $3}' | cut -d. -f1)
if [ "$DOCKER_MAJOR_ACTUAL" -lt "$DOCKER_MAJOR_MIN" ]; then
    err "Docker major version >= $DOCKER_MAJOR_MIN required; docker reports '$DOCKER_VERSION_LINE'"
    exit 1
fi
docker compose version >/dev/null 2>&1 || { err "docker compose v2 not available"; exit 1; }
DOCKER_COMPOSE_VERSION=$(docker compose version --short 2>&1)

# ---- 2. Bundle install (asciidoctor, github-markup, commonmarker) -------

info "installing bundled gems"
# Pin gems to vendor/bundle so a fresh clone doesn't pollute system gems
# and to keep the install reproducible from the committed Gemfile.lock.
( cd "$REPO_ROOT" \
    && bundle config set --local path vendor/bundle \
    && bundle install --quiet )

# ---- 3. Download structurizr.war and verify checksum --------------------

if [ -f "$STRUCTURIZR_WAR" ] \
   && ( cd "$TOOLS_DIR" && sha256sum --quiet --check checksums.txt ) >/dev/null 2>&1; then
    info "structurizr.war present and matches pinned checksum"
else
    info "downloading structurizr.war ($STRUCTURIZR_VERSION, ~430 MB)"
    curl --fail --silent --show-error --location \
         --output "$STRUCTURIZR_WAR" \
         "$STRUCTURIZR_URL"
    ( cd "$TOOLS_DIR" && sha256sum --quiet --check checksums.txt ) || {
        err "structurizr.war SHA-256 mismatch against tools/checksums.txt"
        rm -f "$STRUCTURIZR_WAR"
        exit 1
    }
fi
# `java -jar structurizr.war version` emits SLF4J log lines interleaved with
# the version. Extract only the structurizr application version line.
STRUCTURIZR_REPORTED=$(java -jar "$STRUCTURIZR_WAR" version 2>&1 \
    | grep -oE 'structurizr: [^[:space:]]+' \
    | head -1 \
    | sed 's/^structurizr: //' \
    | tr -d '\r')
[ -n "$STRUCTURIZR_REPORTED" ] || {
    err "could not extract version from 'java -jar structurizr.war version' output"
    exit 1
}

# ---- 4. Build cmark-gfm from source at pinned tag -----------------------

# Probe existing install: try `--version`. If it errors out (e.g., missing
# shared libraries from a stale build), treat as "not present" and rebuild.
CMARK_OK=no
if [ -x "$CMARK_BIN" ]; then
    if EXISTING_OUT=$( "$CMARK_BIN" --version 2>/dev/null ); then
        EXISTING_TAG=$(printf '%s' "$EXISTING_OUT" | head -1 | awk '{print $2}')
        if [ "$EXISTING_TAG" = "$CMARK_GFM_TAG" ]; then
            info "cmark-gfm $EXISTING_TAG present"
            CMARK_OK=yes
        else
            info "rebuilding cmark-gfm: have $EXISTING_TAG, want $CMARK_GFM_TAG"
        fi
    else
        info "rebuilding cmark-gfm: existing binary failed to run"
    fi
fi
if [ "$CMARK_OK" = "no" ]; then
    info "building cmark-gfm $CMARK_GFM_TAG from source"
    rm -rf "$CMARK_SRC_DIR" "$CMARK_PREFIX"
    rm -f "$CMARK_BIN"
    git clone --quiet --depth 1 --branch "$CMARK_GFM_TAG" \
        https://github.com/github/cmark-gfm.git "$CMARK_SRC_DIR"
    # RPATH '$ORIGIN/../lib' makes the installed binary find its libs in
    # cmark-prefix/lib relative to its own location, so the binary works
    # without any LD_LIBRARY_PATH setup.
    ( cd "$CMARK_SRC_DIR" \
        && mkdir -p build \
        && cd build \
        && cmake -DCMAKE_BUILD_TYPE=Release \
                 -DCMAKE_INSTALL_PREFIX="$CMARK_PREFIX" \
                 -DCMAKE_INSTALL_RPATH='$ORIGIN/../lib' \
                 -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
                 -DCMARK_TESTS=OFF \
                 -DCMARK_STATIC=OFF \
                 -DCMARK_LIB_FUZZER=OFF .. >/dev/null \
        && make --silent --jobs="$(nproc)" >/dev/null \
        && make --silent install >/dev/null )
    ln -sfn "$CMARK_PREFIX/bin/cmark-gfm" "$CMARK_BIN"
fi
CMARK_REPORTED=$( "$CMARK_BIN" --version 2>&1 | head -1 )

# ---- 5. Verify submodules -----------------------------------------------

[ -d "$REPO_ROOT/vendor/arc42-generator/.git" ] \
    || [ -f "$REPO_ROOT/vendor/arc42-generator/.git" ] \
    || { err "vendor/arc42-generator submodule not initialized; run: git submodule update --init --recursive"; exit 1; }

# arc42-generator's own arc42-template submodule pin is the version it shipped
# with at the time of arc42-generator's own pin, and is too old for the
# current Templates.groovy layout expectations. We override it locally to a
# SHA we choose, recorded in tools/arc42-template-pin.txt — this gives V1
# and V2 a consistent authority that we control deterministically.
readonly ARC42_TEMPLATE_PIN_FILE="$TOOLS_DIR/arc42-template-pin.txt"
[ -f "$ARC42_TEMPLATE_PIN_FILE" ] || { err "$ARC42_TEMPLATE_PIN_FILE missing"; exit 1; }
ARC42_TEMPLATE_PIN=$(tr -d '[:space:]' < "$ARC42_TEMPLATE_PIN_FILE")
[ -n "$ARC42_TEMPLATE_PIN" ] || { err "$ARC42_TEMPLATE_PIN_FILE is empty"; exit 1; }

ARC42_TEMPLATE_DIR="$REPO_ROOT/vendor/arc42-generator/arc42-template"
[ -d "$ARC42_TEMPLATE_DIR" ] \
    || { err "$ARC42_TEMPLATE_DIR missing; run: git submodule update --init --recursive"; exit 1; }
CURRENT=$( cd "$ARC42_TEMPLATE_DIR" && git rev-parse HEAD )
if [ "$CURRENT" != "$ARC42_TEMPLATE_PIN" ]; then
    info "checking out arc42-template at pinned SHA $ARC42_TEMPLATE_PIN"
    ( cd "$ARC42_TEMPLATE_DIR" && git fetch --quiet origin && git checkout --quiet "$ARC42_TEMPLATE_PIN" )
fi
[ -f "$ARC42_TEMPLATE_DIR/EN/adoc/01_introduction_and_goals.adoc" ] \
    || { err "$ARC42_TEMPLATE_DIR/EN/adoc/ layout not found at pinned SHA — pin may be too old"; exit 1; }

# ---- 6. Write tools/versions.txt ----------------------------------------

info "writing $VERSIONS_FILE"
{
    printf 'java\t%s\n'              "$JAVA_VERSION_LINE"
    printf 'ruby\t%s\n'              "$RUBY_VERSION_LINE"
    printf 'bundler\t%s\n'           "$(bundle --version 2>&1)"
    printf 'docker\t%s\n'            "$DOCKER_VERSION_LINE"
    printf 'docker-compose\t%s\n'    "$DOCKER_COMPOSE_VERSION"
    printf 'structurizr.war\t%s\n'   "$STRUCTURIZR_VERSION"
    printf 'structurizr-reported\t%s\n' "$STRUCTURIZR_REPORTED"
    printf 'cmark-gfm\t%s\n'         "$CMARK_GFM_TAG"
    printf 'cmark-gfm-reported\t%s\n' "$CMARK_REPORTED"
    printf 'arc42-template\t%s\n'    "$ARC42_TEMPLATE_PIN"
} > "$VERSIONS_FILE"

info "done"
