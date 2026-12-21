require File.dirname(__FILE__) + '/spec_helper'

describe RedCloth do
  it "passes whole UTF-8 characters to a custom preformatted escape method" do
    formatter = Module.new do
      include RedCloth::Formatters::HTML

      def escape_pre(text)
        super(text.upcase)
      end
    end
    examples = {
      "bc. ä€😀" => "<pre><code>Ä€😀</code></pre>",
      "pre. ä€😀" => "<pre>Ä€😀</pre>",
      "<pre>ä€😀</pre>" => "<pre>Ä€😀</pre>",
      "<code>ä€😀</code>" => "<p><code>Ä€😀</code></p>"
    }

    examples.each do |input, expected|
      expect(RedCloth.new(input).to(formatter)).to eq(expected)
    end
  end

  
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
end
