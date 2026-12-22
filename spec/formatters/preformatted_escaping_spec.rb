require_relative "../spec_helper"

describe "Preformatted escaping" do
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
end
