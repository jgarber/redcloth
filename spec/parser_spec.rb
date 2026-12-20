require File.dirname(__FILE__) + '/spec_helper'

describe RedCloth do
  
  describe "#new" do
    it "should accept options" do
      expect {
        RedCloth.new("test", [:hard_breaks])
      }.not_to raise_error
    end
  end
  
  it "should have a VERSION" do
    expect(RedCloth.const_defined?("VERSION")).to be_truthy
    expect(RedCloth::VERSION.const_defined?("STRING")).to be_truthy
  end
  
  it "should show the version as a string" do
    RedCloth::VERSION::STRING.should == RedCloth::VERSION.to_s
    RedCloth::VERSION.should == RedCloth::VERSION::STRING
  end
  
  it "should have EXTENSION_LANGUAGE" do
    RedCloth.const_defined?("EXTENSION_LANGUAGE").should be_truthy
    RedCloth::EXTENSION_LANGUAGE.should_not be_empty
    RedCloth::DESCRIPTION.should include(RedCloth::EXTENSION_LANGUAGE)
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

  it "preserves content after an unterminated single-quoted block attribute" do
    input = "<div title='oops>broken</div> tail"

    expect(RedCloth.new(input, [:filter_html]).to_html)
      .to eq("<p>&lt;div title=&#8217;oops&gt;broken&lt;/div&gt; tail</p>")
  end

  it "accepts greater-than signs inside a closed quoted HTML attribute" do
    input = %(<b title="left > right">fine</b>)

    expect(RedCloth.new(input).to_html).to eq("<p>#{input}</p>")
  end

  it "should not segfault on an unfinished html block with filter_html" do
    lambda { RedCloth.new(%Q{<hr> Some text}, [:filter_html]).to_html }.should_not raise_error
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

  it "keeps punctuation inside a bracketed image URL and resumes after the bracket" do
    input = "[!a!:b*] and [!a!:b?]."
    expect(RedCloth.new(input).to_html).to eq(
      %(<p><a href="b*"><img src="a" alt="" /></a> and <a href="b?"><img src="a" alt="" /></a>.</p>)
    )
  end

  it "resolves aliases for bracketed images" do
    input = "[!a!:site]\n\n[site]https://example.com"
    expect(RedCloth.new(input).to_html).to eq(%(<p><a href="https://example.com"><img src="a" alt="" /></a></p>))
  end

  it "resolves aliases whose URL trims to an empty value" do
    input = %([id]#\n\n"label":id)

    expect(RedCloth.new(input).to_html).to eq("<p>#</p>\n<p><a href=\"\">label</a></p>")
  end

  it "should strip carriage returns" do
    input = "This is a paragraph\r\n\r\nThis is a\r\nline break.\r\n\r\n<div>\r\ntest\r\n\r\n</div>"
    html = "<p>This is a paragraph</p>\n<p>This is a<br />\nline break.</p>\n<div>\n<p>test</p>\n</div>"
    RedCloth.new(input).to_html.should == html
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
  
  it "preserves non-ASCII text and the bytes that follow it" do
    expect(RedCloth.new("Müller 😀 *lives* in 東京").to_html)
      .to eq("<p>Müller 😀 <strong>lives</strong> in 東京</p>")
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
