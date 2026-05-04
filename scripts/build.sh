#!/usr/bin/env bash
#
# build.sh — top-level entry point: runs Stages 1..5 to produce the
# committable artifacts at the wiki root.

set -euo pipefail

readonly REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly VERSIONS_FILE="$REPO_ROOT/tools/versions.txt"

err()  { printf 'build: ERROR: %s\n' "$*" >&2; }
info() { printf 'build: %s\n' "$*"; }

cd "$REPO_ROOT"
mkdir -p build

# ============================================================================
# Stage 1 — Pre-flight
# ============================================================================
info "Stage 1: pre-flight"

[ -f "$VERSIONS_FILE" ] || { err "$VERSIONS_FILE missing — run scripts/install-tools.sh"; exit 1; }

declare -A PINNED
while IFS=$'\t' read -r key value; do
    [ -n "${key:-}" ] || continue
    PINNED["$key"]="$value"
done < "$VERSIONS_FILE"

assert_match() {
    local key="$1" actual="$2"
    local pinned="${PINNED[$key]:-}"
    [ -n "$pinned" ] || { err "no pin recorded for $key in versions.txt"; exit 1; }
    [ "$actual" = "$pinned" ] || {
        err "$key version drift: pinned='$pinned' actual='$actual'"
        exit 1
    }
}

assert_match "java"           "$(java --version 2>&1 | head -1)"
assert_match "ruby"           "$(ruby --version 2>&1)"
assert_match "bundler"        "$(bundle --version 2>&1)"
assert_match "docker"         "$(docker --version 2>&1)"
assert_match "docker-compose" "$(docker compose version --short 2>&1)"
assert_match "structurizr-reported" "$(java -jar tools/structurizr.war version 2>&1 \
    | grep -oE 'structurizr: [^[:space:]]+' | head -1 \
    | sed 's/^structurizr: //' | tr -d '\r')"
assert_match "cmark-gfm-reported"   "$(tools/bin/cmark-gfm --version 2>&1 | head -1)"
assert_match "pandoc-reported"      "$(tools/bin/pandoc --version 2>&1 | head -1)"

# Submodule pinned commit. `git submodule status` reads from the index,
# so it works whether or not the submodule has been committed yet (the
# leading character indicates state: ' ' clean, '-' uninitialized, '+'
# checkout differs from index, 'U' merge conflicts).
SUBMOD_STATUS=$(git submodule status vendor/arc42-generator 2>&1 | head -1)
SUBMOD_FLAG=$(printf '%s' "$SUBMOD_STATUS" | cut -c1)
case "$SUBMOD_FLAG" in
    '-') err "vendor/arc42-generator not initialized; run: git submodule update --init --recursive"; exit 1 ;;
    '+') err "vendor/arc42-generator HEAD differs from pin (status: $SUBMOD_STATUS)"; exit 1 ;;
    'U') err "vendor/arc42-generator has merge conflicts"; exit 1 ;;
esac

# Nested arc42-template submodule initialized at the SHA enforced by
# install-tools.sh from tools/arc42-template-pin.txt.
[ -f vendor/arc42-generator/arc42-template/EN/adoc/01_introduction_and_goals.adoc ] \
    || { err "vendor/arc42-generator's arc42-template at wrong revision; run scripts/install-tools.sh"; exit 1; }

# ============================================================================
# Stage 2 — Validate
# ============================================================================
info "Stage 2: validate (runs V1..V5)"
scripts/validate.sh

# ============================================================================
# Stage 3 — Render wiki-frame fragments
# ============================================================================
# (validate.sh already invokes render-wiki-frame.sh between V2 and V4 to
# give V4 inputs; calling it again here is idempotent and ensures the
# build/wiki-frame/ outputs reflect the current source.)
info "Stage 3: render wiki-frame"
scripts/render-wiki-frame.sh

# ============================================================================
# Stage 4 — Stage to wiki root
# ============================================================================
info "Stage 4: stage to wiki root"
scripts/stage-to-wiki-root.sh

# ============================================================================
# Stage 5 — Idempotence check
# ============================================================================
info "Stage 5: idempotence check"
SCRATCH="$REPO_ROOT/build/idempotence-check"
rm -rf "$SCRATCH"
mkdir -p "$SCRATCH"
scripts/stage-to-wiki-root.sh "$SCRATCH"

diverged=0
shopt -s nullglob
for f in "$SCRATCH"/*.md "$SCRATCH"/images/*; do
    rel="${f#"$SCRATCH"/}"
    if ! cmp --quiet "$f" "$REPO_ROOT/$rel" 2>/dev/null; then
        err "non-deterministic output: $rel"
        diverged=$((diverged + 1))
    fi
done
shopt -u nullglob

if [ "$diverged" -gt 0 ]; then
    err "$diverged file(s) differ between two clean builds"
    exit 1
fi
rm -rf "$SCRATCH"

info "build complete"
