#!/usr/bin/env ruby
# frozen_string_literal: true
#
# v7-opd-opl-coherence.rb
#
# For each src/opm/<opd>/ subdirectory:
#   1. Parse opl.txt with the V6 EBNF parser, extract the entity-name
#      set from the productions named in iso-19450-opd-coherence.txt.
#   2. Parse opd.svg as XML, extract the text-content set of every
#      <text> element.
#   3. Assert the two sets are equal (whitespace-trimmed).
#
# Invoked by v7-opd-opl-coherence.sh after gap checks have confirmed
# both pin files and at least one opl.txt input exist.

require 'pathname'
require 'rexml/document'
require 'set'

ebnf_path      = ARGV[0] or abort 'usage: v7-opd-opl-coherence.rb <ebnf> <coherence> <opm-dir>'
coherence_path = ARGV[1] or abort 'usage: v7-opd-opl-coherence.rb <ebnf> <coherence> <opm-dir>'
opm_dir        = ARGV[2] or abort 'usage: v7-opd-opl-coherence.rb <ebnf> <coherence> <opm-dir>'

EBNF       = Pathname.new(ebnf_path)
COHERENCE  = Pathname.new(coherence_path)
OPM        = Pathname.new(opm_dir)

# The coherence file lists, one per line, the names of OPL productions
# that introduce entity names in the parse tree. The V6 parser is
# reused; we walk its parse tree and collect entity strings from those
# productions.
ENTITY_PRODUCTIONS = COHERENCE.readlines.map(&:strip).reject { |l| l.empty? || l.start_with?('#') }

# --- Parse helpers --------------------------------------------------------

def opl_entity_names(_opl_text, _productions)
  # Stub: requires the V6 EBNF→PEG translator from v6-opl-syntax.rb.
  # Reached only when the pin files exist and src/opm/ has opl.txt
  # content (the shell wrapper enforces). This is part of Phase 4 step 2.
  raise NotImplementedError,
        "OPL entity extraction pending: V6's EBNF→PEG translator is " \
        "the prerequisite. Phase 4 step 2 of wiki-definition.md."
end

def svg_text_content(svg_text)
  doc = REXML::Document.new(svg_text)
  texts = []
  doc.each_element('//text') { |el| texts << el.text.to_s.strip if el.text }
  Set.new(texts.reject(&:empty?))
end

# --- Per-OPD coherence check ---------------------------------------------

failed = 0
opd_dirs = OPM.children.select(&:directory?).sort

opd_dirs.each do |opd|
  opl_file = opd / 'opl.txt'
  svg_file = opd / 'opd.svg'

  unless opl_file.exist? && svg_file.exist?
    failed += 1
    warn "V7: FAIL #{opd.basename}: missing opl.txt or opd.svg"
    next
  end

  opl_entities = Set.new(opl_entity_names(opl_file.read, ENTITY_PRODUCTIONS))
  svg_entities = svg_text_content(svg_file.read)

  only_in_opl = opl_entities - svg_entities
  only_in_svg = svg_entities - opl_entities

  if only_in_opl.empty? && only_in_svg.empty?
    next
  end

  failed += 1
  warn "V7: FAIL #{opd.basename}"
  only_in_opl.each { |e| warn "  in OPL but not SVG: #{e}" }
  only_in_svg.each { |e| warn "  in SVG but not OPL: #{e}" }
end

if failed.positive?
  warn "V7: #{failed}/#{opd_dirs.size} OPD(s) failed coherence"
  exit 1
end

puts "V7: PASS (#{opd_dirs.size} OPD(s))"
