require File.dirname(__FILE__) + '/../spec_helper'

describe "LaTeX" do
  examples_from_yaml do |doc|
    RedCloth.new(doc['in']).to_latex
  end
  
  it "should not raise an error when orphaned parentheses in a link are followed by punctuation and words in LaTeX" do
    expect { 
      RedCloth.new(%Q{Test "(read this":http://test.host), ok}).to_latex
    }.not_to raise_error
  end
end
describe "LaTeX dimension signs" do
  it "keeps literal dimensions with the option" do
    input = %q{Size: 2x3, 2 x 3, 2.5" x 4".}

    expect(RedCloth.new(input, [:no_dimension_signs]).to_latex.strip).to eq(input)
  end
end
