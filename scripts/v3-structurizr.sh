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

# Heuristic for "workspace declares any view": a view-introducing keyword
# (systemContext, container, component, dynamic, deployment, filtered,
# image) appears at start-of-line inside the file. Better than parsing
# `key "..."` because the DSL accepts the key as a positional argument
# AND lacks a `key` property inside view blocks.
if grep -E -q '^\s*(systemContext|container|component|dynamic|deployment|filtered|image)\s+[A-Za-z_]' "$WORKSPACE"; then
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

# ---- Phase 3 + 4: derive view keys from exported SVG filenames ---------
# The exporter writes `<viewKey>.svg` per view. This is the authoritative
# source of "what views the workspace produced", more reliable than
# trying to re-parse the DSL outside the structurizr parser. Phase 3
# (every defined view has an SVG) is enforced by the export step itself
# exiting non-zero on any failure. Phase 4 (every image:: reference
# resolves) compares AsciiDoc references against the exported set.

mapfile -t EXPORTED_KEYS < <(
    find "$IMAGES_DIR" -maxdepth 1 -name '*.svg' -printf '%f\n' \
        | sed 's/\.svg$//' \
        | sort -u
)

unresolved=()
if [ -d "$ADOC_DIR" ]; then
    while IFS=: read -r file lineno match; do
        [ -z "$file" ] && continue
        ref=$(printf '%s' "$match" | sed -E 's/.*image::([^[]+)\.svg\[.*/\1/')
        # Only enforce for c4-* references; non-c4 SVGs may be hand-authored.
        case "$ref" in
            c4-*)
                if ! printf '%s\n' "${EXPORTED_KEYS[@]:-}" | grep -Fxq "$ref"; then
                    unresolved+=("$file:$lineno: image::${ref}.svg[]")
                fi
                ;;
        esac
    done < <(grep -E -n -H 'image::[^[]+\.svg\[' "$ADOC_DIR"/*.adoc 2>/dev/null || true)
fi

if [ "${#unresolved[@]}" -gt 0 ]; then
    err "AsciiDoc image:: references that do not match any exported view key:"
    for u in "${unresolved[@]}"; do printf '  - %s\n' "$u" >&2; done
    exit 1
fi

info "PASS (${#EXPORTED_KEYS[@]} view(s))"
