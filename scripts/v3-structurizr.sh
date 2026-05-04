#!/usr/bin/env bash
#
# v3-structurizr.sh
#
# Phase 1: structurizr.war validate    (parser conformance)
# Phase 2: structurizr.war export -svg (renders each view to src/arc42/images/)
# Phase 3: every defined view has a matching SVG on disk
# Phase 4: every image::{key}.svg[] reference in src/arc42/adoc/ resolves
#          to a view key actually defined in src/c4/workspace.dsl

set -euo pipefail

readonly REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly WAR="$REPO_ROOT/tools/structurizr.war"
readonly WORKSPACE="$REPO_ROOT/src/c4/workspace.dsl"
readonly IMAGES_DIR="$REPO_ROOT/src/arc42/images"
readonly ADOC_DIR="$REPO_ROOT/src/arc42/adoc"

err()  { printf 'V3: ERROR: %s\n' "$*" >&2; }
info() { printf 'V3: %s\n' "$*"; }

[ -f "$WAR" ]      || { err "$WAR missing (run scripts/install-tools.sh)"; exit 2; }
[ -f "$WORKSPACE" ] || { err "$WORKSPACE missing"; exit 2; }
mkdir -p "$IMAGES_DIR"

# ---- Phase 1: validate --------------------------------------------------

info "validating $WORKSPACE"
java -jar "$WAR" validate -workspace "$WORKSPACE" || {
    err "structurizr validate exited non-zero"
    exit 1
}

# ---- Phase 2: export ----------------------------------------------------
#
# Note: structurizr writes exports to the workspace file's directory by
# default; -output overrides that. Existing SVGs in IMAGES_DIR are left in
# place if no view of the same key is exported (no auto-clean), so we wipe
# the directory before export to drop stale outputs from removed views.
#
# Important: structurizr's SVG exporter always launches Playwright's
# headless Chromium, even for workspaces with zero views. Skip the export
# step entirely when no view keys are defined — there's nothing to render
# and the browser launch is a system-dependency burden that's irrelevant
# until views exist.

info "wiping stale SVGs in $IMAGES_DIR"
find "$IMAGES_DIR" -maxdepth 1 -name '*.svg' -delete

if grep -E -q '^\s*key\s+"[^"]+"' "$WORKSPACE"; then
    info "exporting views to $IMAGES_DIR"
    java -jar "$WAR" export \
         -workspace "$WORKSPACE" \
         -format svg \
         -output "$IMAGES_DIR" || {
        err "structurizr export exited non-zero"
        exit 1
    }
else
    info "workspace defines no views; skipping export"
fi

# ---- Phase 3: every defined view has a matching SVG ---------------------
# Extract view keys from the DSL: the `key "..."` property inside a view
# block. Grep across all view blocks; the parser is canonical, this is a
# best-effort extractor that mirrors the DSL grammar's `key "<id>"` form.

mapfile -t DEFINED_KEYS < <(
    grep -E '^\s*key\s+"[^"]+"' "$WORKSPACE" \
        | sed -E 's/^\s*key\s+"([^"]+)".*/\1/' \
        | sort -u
)

missing_svgs=()
for key in "${DEFINED_KEYS[@]:-}"; do
    [ -n "$key" ] || continue
    if [ ! -s "$IMAGES_DIR/${key}.svg" ]; then
        missing_svgs+=("$key")
    fi
done
if [ "${#missing_svgs[@]}" -gt 0 ]; then
    err "view key(s) defined in workspace.dsl but no SVG exported:"
    for k in "${missing_svgs[@]}"; do printf '  - %s\n' "$k" >&2; done
    exit 1
fi

# ---- Phase 4: every image::{key}.svg[] reference resolves --------------

unresolved=()
if [ -d "$ADOC_DIR" ]; then
    while IFS=: read -r file lineno match; do
        ref=$(printf '%s' "$match" | sed -E 's/.*image::([^[]+)\.svg\[.*/\1/')
        # Only enforce for c4-* references; non-c4 SVGs may be hand-authored.
        case "$ref" in
            c4-*)
                if ! printf '%s\n' "${DEFINED_KEYS[@]:-}" | grep -Fxq "$ref"; then
                    unresolved+=("$file:$lineno: image::${ref}.svg[]")
                fi
                ;;
        esac
    done < <(grep -E -n -h 'image::[^[]+\.svg\[' "$ADOC_DIR"/*.adoc 2>/dev/null \
             | awk -F: -v adoc="$ADOC_DIR" '{
                 # Reconstruct file:line:match given grep -n with multiple files
                 # using -H (default with multi-file glob).
                 print $0
               }' || true)
    # Re-run grep with -H to get filename in output
    unresolved=()
    while IFS=: read -r file lineno match; do
        [ -z "$file" ] && continue
        ref=$(printf '%s' "$match" | sed -E 's/.*image::([^[]+)\.svg\[.*/\1/')
        case "$ref" in
            c4-*)
                if ! printf '%s\n' "${DEFINED_KEYS[@]:-}" | grep -Fxq "$ref"; then
                    unresolved+=("$file:$lineno: image::${ref}.svg[]")
                fi
                ;;
        esac
    done < <(grep -E -n -H 'image::[^[]+\.svg\[' "$ADOC_DIR"/*.adoc 2>/dev/null || true)
fi

if [ "${#unresolved[@]}" -gt 0 ]; then
    err "AsciiDoc image:: references that do not match any defined view key:"
    for u in "${unresolved[@]}"; do printf '  - %s\n' "$u" >&2; done
    exit 1
fi

info "PASS (${#DEFINED_KEYS[@]} view(s))"
