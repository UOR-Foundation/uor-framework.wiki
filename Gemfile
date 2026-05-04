source "https://rubygems.org"

gem "asciidoctor", "~> 2.0"
gem "github-markup", "~> 5.0"
# github-markup 5.0.1 calls CommonMarker.render_html(...), which is the 0.x
# API. CommonMarker 1.x renamed to `Commonmarker.to_html` and is
# incompatible. Pin to the last 0.x series until github-markup ships a
# 1.x-compatible release.
gem "commonmarker", "~> 0.23"
