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

  it "should not segfault on a badly formatted table" do
    RedCloth.new(%Q{| one | two |\nthree | four |}).to_html.should =~ /td/
  end

  it "should not segfault on a table without a block end" do
    RedCloth.new("| a | b |\n| c | d |\nh3. foo").to_html.should =~ /h3/
  end

  it "should not segfault on a table with empty cells" do
    RedCloth.new(%Q{|one || |\nthree | four |}).to_html.should =~ /td/
  end

  it "preserves content after an unterminated quoted HTML attribute" do
    input = %(<b><i>Before <a href="https://example.com”>Website</a> after</i></b>)

    output = RedCloth.new(input).to_html
    expect(output).to include("&lt;a", "Website", "after</i></b>")
  end

  it "should parse RedCloth::VERSION in input" do
    RedCloth.new("RedCloth::VERSION").to_html.should == "<p>#{RedCloth::VERSION::STRING}</p>"
  end

  it "should not parse RedCloth::VERSION if it's not on a line by itself" do
    input = "RedCloth::VERSION won't output the RedCloth::VERSION unless it's on a line all by itself.\n\nRedCloth::VERSION"
    html = "<p>RedCloth::<span class=\"caps\">VERSION</span> won&#8217;t output the RedCloth::<span class=\"caps\">VERSION</span> unless it&#8217;s on a line all by itself.</p>\n<p>#{RedCloth::VERSION::STRING}</p>"
    RedCloth.new(input).to_html.should == html
  end

  it "should output the RedCloth::VERSION if it's labeled on a line by itself" do
    input = "RedCloth::VERSION: RedCloth::VERSION"
    html = "<p>RedCloth::VERSION: #{RedCloth::VERSION::STRING}</p>"
    RedCloth.new(input).to_html.should == html
  end

  it "should output the RedCloth::VERSION if it's labeled in a sentence on a line by itself" do
    input = "RedCloth version RedCloth::VERSION"
    html = "<p>RedCloth version #{RedCloth::VERSION::STRING}</p>"
    RedCloth.new(input).to_html.should == html
  end

  it "should output the RedCloth::VERSION in brackets" do
    input = "The current RedCloth version is [RedCloth::VERSION]"
    html = "<p>The current RedCloth version is #{RedCloth::VERSION::STRING}</p>"
    RedCloth.new(input).to_html.should == html
  end

  it "keeps balanced URL parentheses and trims a long mixed punctuation suffix" do
    url = 'https://example.test/nested(page)'
    suffix = ')' * 300 + '()!'
    input = %("link":#{url}#{suffix})

    expect(RedCloth.new(input).to_html).to eq(%(<p><a href="#{url}">link</a>#{suffix}</p>))
  end

  it "renders and continues ordered lists with large start values" do
    [2_147_483_647, 2_160_431_456, 92_233_720_368_547_758_080].each do |start|
      input = "##{start} First\n# Second\n\n#_ Third"
      output = RedCloth.new(input).to_html

      expect(output).to include(%(<ol start="#{start}">))
      expect(output).to include(%(<ol start="#{start + 2}">))
      expect(output.scan(/<li>(.*?)<\/li>/).flatten).to eq(%w[First Second Third])
    end
  end

  it "should not add spurious li tags to the end of markup" do
    input         = "* one\n* two\n* three \n\n"
    failing_input = "* one\n* two\n* three \n\n\n"
    RedCloth.new(input).to_html.should_not match(/<li>$/)
    RedCloth.new(failing_input).to_html.should_not match(/<li>$/)
  end

  if RUBY_VERSION > "1.9.0"
    it "should preserve character encoding" do
      input = "This is an ISO-8859-1 string".dup
      input.force_encoding 'iso-8859-1'

      output = RedCloth.new(input).to_html

      output.should == "<p>This is an <span class=\"caps\">ISO</span>-8859-1 string</p>"
      output.encoding.to_s.should == "ISO-8859-1"
    end

    it "preserves the document encoding in link text and titles" do
      input = '"café (très <bien>)":https://example.test'.encode("ISO-8859-1")
      expected = '<p><a href="https://example.test" title="très &lt;bien&gt;">café</a></p>'.encode(input.encoding)

      output = RedCloth.new(input).to_html

      expect(output.encoding).to eq(input.encoding)
      expect(output).to eq(expected)
    end

    it "should not raise ArgumentError: invalid byte sequence" do
      s = "\xa3".dup
      s.force_encoding 'iso-8859-1'
      lambda { RedCloth.new(s).to_html }.should_not raise_error
    end
  end
end
describe "HTML with smart quotes disabled" do
  it "keeps straight quotes and apostrophes while rendering Textile markup" do
    input = %q{She said "*hello*" and 'goodbye'. Don't go.}

    expect(RedCloth.new(input, [:no_smart_quotes]).to_html)
      .to eq(%q{<p>She said "<strong>hello</strong>" and 'goodbye'. Don't go.</p>})
  end

  it "keeps straight possessive apostrophes after emphasis" do
    input = "_Chinatown_'s, _Jaws_'s"

    expect(RedCloth.new(input, [:no_smart_quotes]).to_html)
      .to eq("<p><em>Chinatown</em>'s, <em>Jaws</em>'s</p>")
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

describe "SVG in Textile" do
  let(:svg) do
    "<svg>\n<style>.st3{fill:#FFFFFF !important}</style>\n\n<text>*ABC*</text>\n</svg>"
  end

  it "preserves standalone SVG content and blank lines" do
    expect(RedCloth.new(svg).to_html).to eq(svg)
  end

  it "preserves SVG in a list item and resumes Textile after it" do
    input = "* #{svg}\n* *next*"

    expect(RedCloth.new(input).to_html)
      .to eq("<ul>\n\t<li>#{svg}</li>\n\t<li><strong>next</strong></li>\n</ul>")
  end

  it "preserves nested SVG, comments, and CDATA as inline HTML" do
    nested = %q{<svg title="left > right"><!-- </svg> --><![CDATA[</svg>]]><svg/><svg><text>*NEST*</text></svg><text>*OUTER*</text></svg>}
    input = "*Before* #{nested} *after*"

    expect(RedCloth.new(input).to_html).to eq("<p><strong>Before</strong> #{nested} <strong>after</strong></p>")
    expect(RedCloth.new(input, [:lite_mode]).to_html).to eq("<strong>Before</strong> #{nested} <strong>after</strong>")
  end

  it "preserves an unfinished SVG through the end of the document" do
    input = "Before <svg><!-- unfinished *SVG*"

    expect(RedCloth.new(input).to_html).to eq("<p>#{input}</p>")
  end

  it "escapes all SVG tags with filter_html in full and lite mode" do
    input = '<svg><foreignObject><code>ABC</code></foreignObject></svg>'
    escaped = '&lt;svg&gt;&lt;foreignObject&gt;&lt;code&gt;ABC&lt;/code&gt;&lt;/foreignObject&gt;&lt;/svg&gt;'

    expect(RedCloth.new(input, [:filter_html]).to_html).to eq(escaped)
    expect(RedCloth.new(input, [:filter_html, :lite_mode]).to_html).to eq(escaped)
  end

  it "keeps SVG tags outside the sanitize_html allowlist" do
    input = '<svg><foreignObject>example</foreignObject></svg> *after*'

    expect(RedCloth.new(input, [:sanitize_html]).to_html).to eq("<p>example <strong>after</strong></p>")
    expect(RedCloth.new(input, [:sanitize_html, :lite_mode]).to_html).to eq("example <strong>after</strong>")
  end
end
