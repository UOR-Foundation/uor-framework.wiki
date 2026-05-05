#!/usr/bin/env ruby
# frozen_string_literal: true
#
# tools/opl-to-svg.rb
#
# Bootstrap helper: generates an OPM-style SVG diagram from an OPL file.
# This is a one-time / occasional developer aid, NOT part of the build
# pipeline. The committed `src/opm/<opd>/opd.svg` is a source artifact;
# V7 verifies coherence between it and the matching `opl.txt`. Run this
# script to produce an initial SVG when adding a new OPD or to refresh
# the SVG after editing the OPL; the author may then hand-tune the SVG
# layout before committing.
#
# Usage:
#   bundle exec ruby tools/opl-to-svg.rb <opl-path> [<svg-path>]
#
# If <svg-path> is omitted, writes to <opl-path>'s sibling `opd.svg`.
#
# Layout: a deterministic grid. Objects render as rectangles, processes
# as ellipses, environmental things with dashed borders. Each entity
# receives one <text> element whose content equals the entity name
# (V7's coherence check verifies this set against the OPL declaration
# set).
#
# Inference rules for entity kind:
#   - An entity declared with object-modifiers including "and physical"
#     or just "environmental" or "physical" alone → object.
#   - An entity declared with "informatical" alone is structurally
#     ambiguous in the grammar (object-declaration matches first per PEG
#     ordered choice), but procedural-link sentences disambiguate at
#     authoring time: an entity that appears as the subject of "yields",
#     "consumes", "affects", "requires", "invokes", or "changes" is a
#     process; an entity that appears as the subject of "handles" is an
#     object (agent of a process).
#   - When neither applies, default to object.

require 'pathname'
require 'set'

opl_path  = ARGV[0] or abort 'usage: opl-to-svg.rb <opl-path> [<svg-path>]'
svg_path  = ARGV[1] || (Pathname.new(opl_path).dirname + 'opd.svg').to_s

OPL = Pathname.new(opl_path).read

# --- Lex and classify entities -------------------------------------------

declarations = []  # [name, :object|:process, environmental?]
process_subjects   = Set.new  # names that are the subject of a process verb
object_subjects    = Set.new  # names that are the subject of "handles"

OPL.each_line do |raw|
  line = raw.strip
  next if line.empty?

  # Strip the trailing period for analysis.
  body = line.chomp('.').rstrip

  # Object/process declaration: "<Name> is [environmental] [and] <essence>."
  if body =~ /\A(.+?)\s+is\s+(.+)\z/
    name = Regexp.last_match(1).strip
    rest = Regexp.last_match(2).strip
    case rest
    when /\Aenvironmental\s+and\s+(physical|informatical)\z/
      essence = Regexp.last_match(1)
      declarations << [name, essence == 'physical' ? :object : :process_or_object, true]
      next
    when /\Aenvironmental\z/
      declarations << [name, :object, true]
      next
    when /\A(physical|informatical)\z/
      essence = Regexp.last_match(1)
      declarations << [name, essence == 'physical' ? :object : :process_or_object, false]
      next
    end
  end

  # Procedural links — subject classification.
  case body
  when /\A(.+?)\s+(?:yields|consumes|affects|requires|invokes|changes)\s+/
    process_subjects << Regexp.last_match(1).strip
  when /\A(.+?)\s+handles\s+(.+)\z/
    object_subjects  << Regexp.last_match(1).strip
    process_subjects << Regexp.last_match(2).strip
  end
end

# Resolve :process_or_object using the subject sets.
entities = declarations.map do |name, kind, env|
  resolved =
    case kind
    when :object  then :object
    when :process_or_object
      if process_subjects.include?(name)
        :process
      else
        # Default to :object for entities not used as the subject of a
        # process-verb sentence (e.g., data-only entities like Trace,
        # Compiled Executable, Type Vocabulary).
        :object
      end
    end
  [name, resolved, env]
end

# --- Layout ---------------------------------------------------------------
#
# Grid: 4 columns; row height 100; col width 240; padding 30.

cols      = 4
col_w     = 240
row_h     = 100
pad       = 30
shape_w   = 200
shape_h   = 60

rows = (entities.size + cols - 1) / cols
total_w = pad * 2 + cols * col_w
total_h = pad * 2 + rows * row_h

# --- SVG emission --------------------------------------------------------

def xml_escape(s)
  s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
end

shapes = []
texts  = []

entities.each_with_index do |(name, kind, env), i|
  c = i % cols
  r = i / cols
  cx = pad + c * col_w + col_w / 2
  cy = pad + r * row_h + row_h / 2
  x  = cx - shape_w / 2
  y  = cy - shape_h / 2

  stroke = '#1f2933'
  fill   = case kind
           when :object  then '#dce7f4'  # light blue rectangle
           when :process then '#f4ddc7'  # light orange ellipse
           end
  stroke_dasharray = env ? ' stroke-dasharray="6 4"' : ''

  shape =
    case kind
    when :object
      %(<rect x="#{x}" y="#{y}" width="#{shape_w}" height="#{shape_h}" rx="6" ry="6" ) +
        %(fill="#{fill}" stroke="#{stroke}" stroke-width="2"#{stroke_dasharray} />)
    when :process
      %(<ellipse cx="#{cx}" cy="#{cy}" rx="#{shape_w / 2}" ry="#{shape_h / 2}" ) +
        %(fill="#{fill}" stroke="#{stroke}" stroke-width="2"#{stroke_dasharray} />)
    end
  shapes << shape

  texts << %(<text x="#{cx}" y="#{cy + 5}" text-anchor="middle" ) +
           %(font-family="Helvetica, Arial, sans-serif" font-size="14" fill="#1f2933">) +
           %(#{xml_escape(name)}</text>)
end

svg = <<~SVG
  <?xml version="1.0" encoding="UTF-8"?>
  <svg xmlns="http://www.w3.org/2000/svg" width="#{total_w}" height="#{total_h}" viewBox="0 0 #{total_w} #{total_h}">
    <rect x="0" y="0" width="#{total_w}" height="#{total_h}" fill="#ffffff"/>
    #{shapes.join("\n  ")}
    #{texts.join("\n  ")}
  </svg>
SVG

File.write(svg_path, svg)
warn "wrote #{svg_path} (#{entities.size} entities)"
