require File.dirname(__FILE__) + '/../spec_helper'

describe "filtered_html" do
  examples_from_yaml do |doc|
    RedCloth.new(doc['in'], [:filter_html]).to_html
  end

  it "should not segfault on an unfinished html block with filter_html" do
    lambda { RedCloth.new(%Q{<hr> Some text}, [:filter_html]).to_html }.should_not raise_error
  end
end
