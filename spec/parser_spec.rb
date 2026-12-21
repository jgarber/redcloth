require File.dirname(__FILE__) + '/spec_helper'

describe RedCloth do
  it "ends parenthesized emphasis before the closing parenthesis" do
    expect(RedCloth.new("(_a_)\n(_b_)").to_html).to eq("<p>(<em>a</em>)<br />\n(<em>b</em>)</p>")
    expect(RedCloth.new("_one_two_").to_html).to eq("<p><em>one_two</em></p>")
    expect(RedCloth.new("_(a_) rest_").to_html).to eq("<p><em>(a_) rest</em></p>")
  end

  
  it "keeps punctuation between emphasis spans outside both spans" do
    expect(RedCloth.new("_a_, then (_b_)").to_html).to eq("<p><em>a</em>, then (<em>b</em>)</p>")
    expect(RedCloth.new("_a_! [_b_]").to_html).to eq("<p><em>a</em>! <em>b</em></p>")
    expect(RedCloth.new("_a_.,(_b_)").to_html).to eq("<p><em>a</em>.,(<em>b</em>)</p>")
    expect(RedCloth.new("_a_); then (_b_)").to_html).to eq("<p><em>a</em>); then (<em>b</em>)</p>")
  end

  it "uses explicit brackets to end each emphasis span" do
    input = "Use [_file_name_] and [_other_file_]"
    expect(RedCloth.new(input).to_html).to eq("<p>Use <em>file_name</em> and <em>other_file</em></p>")
  end

  it "keeps punctuation inside explicitly bracketed emphasis" do
    expect(RedCloth.new("Use [_a_, then b_] now").to_html).to eq("<p>Use <em>a_, then b</em> now</p>")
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
