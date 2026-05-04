#!/usr/bin/env bash
#
# validate.sh — top-level entry point: runs V1..V5 and aggregates a single
# report. Order: V1 -> V3 -> V2 -> wiki-frame render -> V4 -> V5.
# Earlier failures cause later validators to be reported as skipped (their
# inputs do not exist).

set -uo pipefail        # NOT -e: we want to keep going across validators

readonly REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cd "$REPO_ROOT"
mkdir -p build

V1=skip; V2=skip; V3=skip; V4=skip; V5=skip
V1_REASON=""; V2_REASON=""; V3_REASON=""; V4_REASON=""; V5_REASON=""

run_v1() {
    if bundle exec ruby scripts/v1-structural-alignment.rb 2>>build/validate.err; then
        V1=pass
    else
        V1=fail; V1_REASON="see build/validate.err"
    fi
}
run_v3() {
    if scripts/v3-structurizr.sh 2>>build/validate.err; then
        V3=pass
    else
        V3=fail; V3_REASON="see build/validate.err"
    fi
}
run_v2() {
    if scripts/v2-arc42-build.sh 2>>build/validate.err; then
        V2=pass
    else
        V2=fail; V2_REASON="see build/validate.err"
    fi
}
render_frame() {
    scripts/render-wiki-frame.sh 2>>build/validate.err
}
run_v4() {
    # V4 covers chapter markdown produced by V2 and the wiki-frame markdown.
    local targets=()
    if [ -d "vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain" ]; then
        while IFS= read -r f; do targets+=("$f"); done < <(
            find vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain -maxdepth 1 -name '*.md' -type f
        )
    fi
    if [ -d "build/wiki-frame" ]; then
        while IFS= read -r f; do targets+=("$f"); done < <(
            find build/wiki-frame -maxdepth 1 -name '*.md' -type f
        )
    fi
    if [ "${#targets[@]}" -eq 0 ]; then
        V4=skip; V4_REASON="no markdown to validate"; return
    fi
    if scripts/v4-cmark-gfm.sh "${targets[@]}" 2>>build/validate.err; then
        V4=pass
    else
        V4=fail; V4_REASON="see build/validate.err"
    fi
}
run_v5() {
    local targets=()
    if [ -d "vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain" ]; then
        while IFS= read -r f; do targets+=("$f"); done < <(
            find vendor/arc42-generator/build/EN/gitHubMarkdownMP/plain -maxdepth 1 -name '*.md' -type f
        )
    fi
    if [ -d "build/wiki-frame" ]; then
        while IFS= read -r f; do targets+=("$f"); done < <(
            find build/wiki-frame -maxdepth 1 -name '*.md' -type f
        )
    fi
    if [ "${#targets[@]}" -eq 0 ]; then
        V5=skip; V5_REASON="no markdown to validate"; return
    fi
    if scripts/v5-github-markup.sh "${targets[@]}" 2>>build/validate.err; then
        V5=pass
    else
        V5=fail; V5_REASON="see build/validate.err"
    fi
}

: > build/validate.err

run_v1
run_v3
if [ "$V3" = "pass" ]; then run_v2; else V2=skip; V2_REASON="V3 failed"; fi
if [ "$V2" = "pass" ]; then render_frame; fi
if [ "$V2" = "pass" ]; then run_v4; else V4=skip; V4_REASON="V2 failed"; fi
if [ "$V4" = "pass" ]; then run_v5; else V5=skip; V5_REASON="V4 failed or skipped"; fi

emoji() {
    case "$1" in
        pass) printf '[x]' ;;
        fail) printf '[ ]' ;;
        skip) printf '[-]' ;;
    esac
}
report_line() {
    local mark name status reason
    mark=$(emoji "$2")
    name="$1"
    status="$2"
    reason="$3"
    if [ -n "$reason" ]; then
        printf '%s %s (%s — %s)\n' "$mark" "$name" "$status" "$reason"
    else
        printf '%s %s (%s)\n' "$mark" "$name" "$status"
    fi
}

printf '\nValidation report:\n'
report_line "V1 — arc42 structural alignment"      "$V1" "$V1_REASON"
report_line "V3 — Structurizr DSL"                 "$V3" "$V3_REASON"
report_line "V2 — arc42 build pipeline"            "$V2" "$V2_REASON"
report_line "V4 — CommonMark / GFM"                "$V4" "$V4_REASON"
report_line "V5 — GitHub-markup rendering"         "$V5" "$V5_REASON"
printf '\n'

[ "$V1" = "pass" ] && [ "$V2" = "pass" ] && [ "$V3" = "pass" ] \
    && [ "$V4" = "pass" ] && [ "$V5" = "pass" ] && exit 0
exit 1
