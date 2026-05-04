#!/usr/bin/env bash
#
# stage-to-wiki-root.sh
#
# build.sh Stage 4 implementation.
#
# Inputs (already produced by earlier stages):
#   vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain/NN_chapter_name.md
#   build/wiki-frame/{Home.md,_Sidebar.md,_Footer.md}
#   src/arc42/images/*.svg                               (from V3)
#
# Outputs at the wiki repo's root:
#   {01..12}-Title-Case-Name.md                          (12 chapters)
#   Home.md, _Sidebar.md, _Footer.md                     (wiki frame)
#   images/                                              (committed SVGs)
#
# Optional argument: a destination root other than the repo root.
# Used by check-wiki-state.sh and build.sh Stage 5 to stage into a scratch
# directory for comparison against the actual wiki root.

set -euo pipefail

readonly REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly DEST="${1:-$REPO_ROOT}"

readonly GEN_OUT="$REPO_ROOT/vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain"
readonly FRAME_OUT="$REPO_ROOT/build/wiki-frame"
readonly SRC_IMAGES="$REPO_ROOT/src/arc42/images"

err()  { printf 'stage: ERROR: %s\n' "$*" >&2; }
info() { printf 'stage: %s\n' "$*"; }

mkdir -p "$DEST/images"

# ---- 4a. Rename and copy the 12 chapter markdown files ------------------
#
# Transform: NN_chapter_name.md -> NN-Chapter-Name.md
#   - Leading "NN_" -> "NN-"
#   - Remaining "_" -> "-"
#   - Title-case each word; "and" stays lower-case unless it's the first word

title_case_filename() {
    local base="$1"                                 # e.g. 03_context_and_scope
    local num="${base%%_*}"                         # 03
    local rest="${base#*_}"                         # context_and_scope
    local out="$num"
    local IFS=_
    local first=1
    for word in $rest; do
        local cased
        if [ "$word" = "and" ] && [ "$first" -eq 0 ]; then
            cased="and"
        else
            cased="$(printf '%s' "${word:0:1}" | tr '[:lower:]' '[:upper:]')${word:1}"
        fi
        out+="-$cased"
        first=0
    done
    printf '%s' "$out"
}

[ -d "$GEN_OUT" ] || { err "$GEN_OUT missing (V2 must run first)"; exit 2; }

count=0
for src in "$GEN_OUT"/*.md; do
    base=$(basename "$src" .md)
    case "$base" in
        arc42-template-EN) continue ;;              # umbrella file; not staged
        [0-9][0-9]_*) ;;                            # chapter file
        *) continue ;;                              # skip anything else
    esac
    out_name="$(title_case_filename "$base").md"
    cp "$src" "$DEST/$out_name"
    count=$((count + 1))
done
info "staged $count chapter file(s)"

# ---- 4b. Wiki-frame files ----------------------------------------------

[ -d "$FRAME_OUT" ] || { err "$FRAME_OUT missing (render-wiki-frame.sh must run first)"; exit 2; }
for f in Home.md _Sidebar.md _Footer.md; do
    [ -f "$FRAME_OUT/$f" ] || { err "$FRAME_OUT/$f missing"; exit 2; }
    cp "$FRAME_OUT/$f" "$DEST/$f"
done
info "staged wiki-frame files"

# ---- 4c. SVGs ----------------------------------------------------------

if [ -d "$SRC_IMAGES" ] && [ -n "$(ls -A "$SRC_IMAGES" 2>/dev/null | grep -E '\.svg$' || true)" ]; then
    cp "$SRC_IMAGES"/*.svg "$DEST/images/"
    rm -f "$DEST/images/.gitkeep"
    info "staged $(ls "$DEST/images" | wc -l) SVG(s)"
else
    : > "$DEST/images/.gitkeep"
    info "no SVGs to stage; placed images/.gitkeep"
fi

# ---- 4d. Rewrite image references --------------------------------------
# arc42-generator emits image references via the upstream EN/images/ path
# layout. The wiki uses a flat images/ directory at the repo root. Rewrite
# the reference prefix in each staged chapter markdown.

for md in "$DEST"/[0-9][0-9]-*.md; do
    [ -f "$md" ] || continue
    # Match Markdown image syntax: ![alt](path/to/file.svg)
    # Replace any leading path segment with "images/" while preserving the basename.
    sed -E -i 's|!\[([^]]*)\]\(([^)]*/)?([^/)]+\.svg)\)|![\1](images/\3)|g' "$md"
done
info "rewrote image references"
