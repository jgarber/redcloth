require File.dirname(__FILE__) + '/spec_helper'
require_relative 'support/rendering_performance'

describe "Benchmarking", :type => :formatter do
  include RenderingPerformance

  {
    "unfinished acronym titles" => ["AB12(", ""],
    "unfinished image titles" => ["!a(foo ", ")!"],
    "percent escapes in image paths" => ["!%20", ""],
    "punctuation in image paths" => ["![", "end"],
    "unfinished image paths with an open title" => ["![", "end("],
    "unfinished dimensions" => ["1.", "x"],
    "dotted numbers" => ["1.", ""]
  }.each do |description, (fragment, suffix)|
    it "bounds scanning for #{description}", :parser_performance do
      input, output = expect_rendering_to_scale([:filter_html]) do |scale|
        "p. " + fragment * (400 * scale) + suffix
      end
      expect(output).to eq("<p>#{input[3..-1]}</p>")
    end
  end

  it "scans whitespace in HTML blocks once", :parser_performance do
    input, output = expect_rendering_to_scale([:filter_html]) do |scale|
      "<div>text" + " " * (1_600 * scale) + "x</div>"
    end
    expect(output).to eq(input.gsub("<", "&lt;").gsub(">", "&gt;"))
  end

  it "renders long runs of exclamation marks without rescanning them as images", :parser_performance do
    input, output = expect_rendering_to_scale { |scale| "!" * (1_000 * scale) }

    expect(output).to eq("<p>#{input}</p>")
  end

  it "bounds identifier lookahead over repeated punctuation and dimension-like text", :parser_performance do
    ["a-", "a.", "12x"].each do |part|
      input, output = expect_rendering_to_scale { |scale| part * (1_000 * scale) }

      expect(output.gsub("&#215;", "x")).to eq("<p>#{input}</p>")
    end
  end

  it "preserves long unfinished SVG regions without rescanning their contents", :parser_performance do
    input, output = expect_rendering_to_scale do |scale|
      ("<svg>" * (1_000 * scale)) + ("<!-- " * (1_000 * scale)) + "unfinished"
    end

    expect(output).to eq(input)
  end

  {
    "*" => "*a ",
    "@" => "@a ",
    "+" => "+a ",
    "'" => "'a ",
    "??" => "??a ",
    "-" => "-a a-x ",
    "^" => "^a a^x ",
    "~" => "~a a~x ",
    "%" => "%a a%x ",
    "[-" => "[-a ",
    "[^" => "[^a ^x ",
    "[~" => "[~a ~x ",
    "[%" => "[%a %x "
  }.each do |marker, fragment|
    it "renders unmatched #{marker.inspect} phrase openers without rescanning the suffix", :parser_performance do
      input, output = expect_rendering_to_scale([:filter_html]) do |scale|
        "p. " + (fragment * (1_000 * scale)) + "end"
      end

      expect(output).to eq("<p>#{input[3..-1].gsub("'", "&#8217;")}</p>")
    end
  end

  it "ignores phrase closers beyond whitespace the phrase cannot cross", :parser_performance do
    input, output = expect_rendering_to_scale([:filter_html]) do |scale|
      "p. " + ("??a +b -c " * (1_000 * scale)) + "\v end?? tail+ final-"
    end

    expect(output).to eq("<p>#{input[3..-1]}</p>")
  end

  it "ignores change phrase closers inside literal spans", :parser_performance do
    literals = "<notextile>literal-]</notextile> word==literal+=="
    input, output = expect_rendering_to_scale([:filter_html]) do |scale|
      "p. " + ("[-a +b " * (1_000 * scale)) + literals
    end

    expect(output).to eq("<p>#{input[3...-literals.length]}literal-] wordliteral+</p>")
  end

  it "renders the HTML fixtures" do
    fixtures.each_value do |doc|
      if doc['html']
        RedCloth.new(doc['in']).to_html
      end
    end
  end
end
