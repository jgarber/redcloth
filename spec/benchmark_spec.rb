require File.dirname(__FILE__) + '/spec_helper'

describe "Benchmarking", :type => :formatter do
  version = RedCloth::VERSION.is_a?(Module) ? RedCloth::VERSION::STRING : RedCloth::VERSION
  platform = RedCloth.const_defined?(:EXTENSION_LANGUAGE) ? RedCloth::EXTENSION_LANGUAGE : (version < "4.0.0" ? "ruby-regex" : "C")
  
  it "renders long runs of exclamation marks without rescanning them as images" do
    input = "!" * 32_000
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    output = RedCloth.new(input).to_html
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

    expect(output).to eq("<p>#{input}</p>")
    expect(elapsed).to be < 1.0
  end

  it "bounds identifier lookahead over repeated punctuation and dimension-like text" do
    ["a-", "a.", "12x"].each do |part|
      input = part * 24_000
      started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      output = RedCloth.new(input).to_html
      elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

      expect(output.gsub("&#215;", "x")).to eq("<p>#{input}</p>")
      expect(elapsed).to be < 1.0
    end
  end

  it "preserves long unfinished SVG regions without rescanning their contents" do
    input = ("<svg>" * 12_000) + ("<!-- " * 12_000) + "unfinished"
    started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    output = RedCloth.new(input).to_html
    elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at

    expect(output).to eq(input)
    expect(elapsed).to be < 1.0
  end

  it "should not be too slow" do
    # puts "Benchmarking version #{version} compiled in #{platform}..."
    fixtures.each do |name, doc|
      if doc['html']
        RedCloth.new(doc['in']).to_html
      end
    end
  end
end