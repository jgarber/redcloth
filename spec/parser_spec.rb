require File.dirname(__FILE__) + '/spec_helper'

describe RedCloth do
  it "keeps apostrophes outside emphasis and italics" do
    input = "_Chinatown_'s, _Jaws_'s"
    expect(RedCloth.new(input).to_html).to eq("<p><em>Chinatown</em>&#8217;s, <em>Jaws</em>&#8217;s</p>")
    expect(RedCloth.new(input, [:no_smart_quotes]).to_html).to eq("<p><em>Chinatown</em>'s, <em>Jaws</em>'s</p>")
    expect(RedCloth.new("_dogs_' toys").to_html).to eq("<p><em>dogs</em>&#8217; toys</p>")
    expect(RedCloth.new("__Chinatown__’s").to_html).to eq("<p><i>Chinatown</i>’s</p>")
  end

  
  it "keeps later emphasis separate from a possessive suffix and punctuation" do
    input = "_Chinatown_'s, then (_Jaws_)"
    expect(RedCloth.new(input).to_html).to eq("<p><em>Chinatown</em>&#8217;s, then (<em>Jaws</em>)</p>")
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
