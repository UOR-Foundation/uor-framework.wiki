source "https://rubygems.org"

gem "asciidoctor", "~> 2.0"
gem "github-markup", "~> 5.0"
# github-markup 5.0.1 calls CommonMarker.render_html(...), which is the 0.x
# API. CommonMarker 1.x renamed to `Commonmarker.to_html` and is
# incompatible. Pin to the last 0.x series until github-markup ships a
# 1.x-compatible release.
gem "commonmarker", "~> 0.23"

# treetop: PEG parser used by V6 (parses OPL against the pinned EBNF at
# tools/iso-19450-opl.ebnf) and V7 (reuses V6's parser to extract OPL
# entities for SVG cross-reference). Declared in Phase 0 even though
# V6/V7 land in Phase 4 — keeps the Gemfile stable across phases.
gem "treetop", "~> 1.6"
