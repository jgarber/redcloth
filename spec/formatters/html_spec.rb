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
