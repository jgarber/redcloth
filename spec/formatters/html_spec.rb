require File.dirname(__FILE__) + '/../spec_helper'

describe "HTML" do
  examples_from_yaml do |doc|
    RedCloth.new(doc['in']).to_html
  end
  
  it "should not raise an error when orphaned parentheses in a link are followed by punctuation and words in HTML" do
    expect {
      RedCloth.new(%Q{Test "(read this":http://test.host), ok}).to_html
    }.not_to raise_error
  end
end
describe "HTML with smart quotes disabled" do
  it "keeps straight quotes and apostrophes while rendering Textile markup" do
    input = %q{She said "*hello*" and 'goodbye'. Don't go.}

    expect(RedCloth.new(input, [:no_smart_quotes]).to_html)
      .to eq(%q{<p>She said "<strong>hello</strong>" and 'goodbye'. Don't go.</p>})
  end

  it "keeps an opening quote straight across a paragraph break" do
    input = "\"First paragraph.\n\nSecond paragraph."

    expect(RedCloth.new(input, [:no_smart_quotes]).to_html)
      .to eq(%(<p>"First paragraph.</p>\n<p>Second paragraph.</p>))
  end

  it "still escapes apostrophes in HTML attributes" do
    input = %q{!photo.png(It's a photo)!}

    expect(RedCloth.new(input, [:no_smart_quotes]).to_html)
      .to include(%(alt="It&#39;s a photo"))
  end
end

describe "HTML dimension signs" do
  it "preserves dimensions embedded in identifiers" do
    identifiers = %w[
      ag5r-1x1a-grtz file-12x34.png 12x34.png 12x34-preview-final.png photo_1920x1080.jpg
      DE000A13R6X4 7x2ULJWT3TI 7x2uljwt3ti 0x123 0x123abc 0x123_456
    ]

    identifiers.each do |identifier|
      expect(RedCloth.new(identifier).to_html).to eq("<p>#{identifier}</p>")
    end
  end

  it "still converts dimensions with attached units and measurement ranges" do
    input = "2x3-inch, 2x3.5mm, 2x3m2, 2x3-4x5, 1x2x3mm"
    expected = "<p>2&#215;3-inch, 2&#215;3.5mm, 2&#215;3m2, 2&#215;3-4&#215;5, 1&#215;2&#215;3mm</p>"

    expect(RedCloth.new(input).to_html).to eq(expected)
  end

  it "preserves identifiers and still converts measurements in table cells" do
    input = "|ag5r-1x1a-grtz|file-12x34.png|0x123|2x3mm|2x3x4|"
    output = RedCloth.new(input).to_html

    expect(output.scan(/<td>(.*?)<\/td>/).flatten)
      .to eq(%w[ag5r-1x1a-grtz file-12x34.png 0x123 2&#215;3mm 2&#215;3&#215;4])
  end

  it "keeps literal dimensions with the option while processing other markup" do
    input = %q{*Size:* 2x3, 2 x 3, 2x3x4, 2.5" x 4". It's big.}
    expected = %q{<p><strong>Size:</strong> 2x3, 2 x 3, 2x3x4, 2.5" x 4". It&#8217;s big.</p>}

    expect(RedCloth.new(input, [:no_dimension_signs]).to_html).to eq(expected)
  end
end
