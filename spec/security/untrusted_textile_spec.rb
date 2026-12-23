require File.dirname(__FILE__) + '/../spec_helper'
require_relative '../support/rendering_performance'

describe 'rendering untrusted Textile' do
  include RenderingPerformance

  it 'only transforms complete multiline definitions' do
    calls = 0
    formatter = Module.new do
      include RedCloth::Formatters::HTML
      define_method(:after_transform) do |html|
        calls += 1
        super(html)
      end
    end

    RedCloth.new("- a :=\n\n" * 10, [:filter_html]).to(formatter)
    expect(calls).to eq(1)
  end

  it 'escapes deeply nested inline content and resumes formatting in the next paragraph' do
    input = "[_a " * 100 + "<script>x</script>" + " [_a" * 100 + "\n\n*end*"
    html = RedCloth.new(input, [:filter_html]).to_html
    expect(html.scan('<em>').length).to eq(64)
    expect(html.scan('</em>').length).to eq(64)
    expect(html).to include("[_a " * 36 + "&lt;script&gt;x&lt;/script&gt;")
    expect(html).to end_with('<p><strong>end</strong></p>')
  end

  it 'keeps a raw pre block without its input attributes when filtering HTML' do
    input = %q{<pre tabindex="0" autofocus onfocus="alert(1)">example</pre>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<pre>example</pre>')
  end

  it 'keeps a raw inline code element without its input attributes when filtering HTML' do
    input = %q{p. <code tabindex="0" autofocus onfocus="alert(1)">example</code>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<p><code>example</code></p>')
  end

  it 'escapes an unmatched inline code opener when filtering HTML' do
    expect(RedCloth.new('<code>', [:filter_html]).to_html).to eq('<p>&lt;code&gt;</p>')
  end

  it 'continues parsing Textile after an unmatched code opener in lite mode' do
    input = '<code> @example@'
    expect(RedCloth.new(input, [:filter_html, :lite_mode]).to_html).to eq('&lt;code&gt; <code>example</code>')
  end

  it 'filters inline code attributes in lite mode' do
    input = %q{<code onfocus="alert(1)">example</code>}
    expect(RedCloth.new(input, [:filter_html, :lite_mode]).to_html).to eq('<code>example</code>')
  end

  it 'filters the optional raw code tag inside a pre block' do
    input = %q{<pre><code onfocus="alert(1)">example</code></pre>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<pre><code>example</code></pre>')
  end

  it 'escapes an unmatched code opener inside a raw pre block' do
    input = "<pre><code>example</pre>\n\n<code>later</code>"
    expected = "<pre>&lt;code&gt;example</pre>\n<p><code>later</code></p>"
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq(expected)
  end

  it 'preserves whitespace between filtered pre and code tags' do
    input = "<pre title=\"a < b\">\n  <code title=\"c < d\">example</code></pre>"
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq("<pre>\n  <code>example</code></pre>")
  end

  it 'escapes an unterminated raw opener passed to the formatter' do
    formatter = RedCloth.new('', [:filter_html]).extend(RedCloth::Formatters::HTML)
    expect(formatter.raw_preformatted(:text => " \t<pre <code")).to eq(" \t&lt;pre &lt;code")
  end

  it 'escapes raw HTML in double-equals spans when filtering HTML' do
    input = '==<script>alert(1)</script>=='
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>')
  end

  ["|a|%s", "|a|\n%s", "|a|b|\n|c|d| %s"].each do |table|
    it "escapes raw HTML directly after a table in #{table.inspect}" do
      input = table % '<script>alert(1)</script>'
      expect(RedCloth.new(input, [:filter_html]).to_html)
        .to end_with("</table>\n&lt;script&gt;alert(1)&lt;/script&gt;")
    end
  end

  it 'preserves raw HTML directly after a table in the default mode' do
    expect(RedCloth.new("|a|\n<b>x</b>").to_html).to end_with("</table>\n<b>x</b>")
  end

  [:filter_html, :sanitize_html].each do |mode|
    it "removes data URL destinations from text and image links with #{mode}" do
      expect(RedCloth.new('"example":data:text/html,hello', [mode]).to_html).to eq('<p>example</p>')
      expect(RedCloth.new('["example":DATA:text/html,hello]', [mode]).to_html).to eq('<p>example</p>')
      expect(RedCloth.new('[!example.test/x(example)!:data:text/html,hello]', [mode]).to_html)
        .to eq('<p>example</p>')
    end

    it "preserves data URLs in image sources with #{mode}" do
      input = '!data:image/png;base64,AAAA!'
      expect(RedCloth.new(input, [mode]).to_html).to eq('<p><img src="data:image/png;base64,AAAA" alt="" /></p>')
    end
  end

  it 'preserves data URL destinations in the default mode' do
    input = '"example":data:text/html,hello'
    expect(RedCloth.new(input).to_html).to eq('<p><a href="data:text/html,hello">example</a></p>')
  end

  {
    'an image with a JavaScript source' => '!javascript:x(%s)!',
    'a bracketed image with a JavaScript link' => '[!example.test/x(%s)!:javascript:x]'
  }.each do |description, textile|
    it "escapes the fallback title for #{description}" do
      input = textile % '<img src=x onerror=alert(1)>'
      expect(RedCloth.new(input, [:filter_html]).to_html)
        .to eq('<p>&lt;img src=x onerror=alert(1)&gt;</p>')
    end
  end

  it 'sanitizes raw HTML in lite mode' do
    input = '<script>alert(1)</script> <b>keep</b>'
    expect(RedCloth.new(input, [:sanitize_html, :lite_mode]).to_html).to eq('alert(1) <b>keep</b>')
  end

  it 'HTML-escapes double quotes inside single-quoted attribute values' do
    input = %q{<notextile><a title='x" tabindex=0 autofocus onfocus=alert(1) dummy=x'>example</a></notextile>}
    expect(RedCloth.new(input, [:sanitize_html]).to_html)
      .to eq('<a title="x&quot; tabindex=0 autofocus onfocus=alert(1) dummy=x">example</a>')
  end

  it 'keeps a quoted greater-than sign inside a sanitized attribute' do
    input = %q{<a title="a > b" href="https://example.test/">example</a>}
    expect(RedCloth.new(input, [:sanitize_html]).to_html)
      .to eq('<p><a href="https://example.test/" title="a &gt; b">example</a></p>')
  end

  it 'validates the URL scheme from the beginning of the attribute' do
    input = "<a href='javascript:alert(1)//\nhttp:x'>example</a>"
    expect(RedCloth.new(input, [:sanitize_html]).to_html).to eq('<p><a>example</a></p>')
  end

  it 'preserves an unquoted URL including its query value' do
    input = '<a href=https://example.test/?a=b&c=d>example</a>'
    expect(RedCloth.new(input, [:sanitize_html]).to_html)
      .to eq('<p><a href="https://example.test/?a=b&c=d">example</a></p>')
  end

  it 'escapes literal less-than signs in preformatted text once' do
    input = '<pre><code>1 < 2</code></pre>'
    expect(RedCloth.new(input, [:sanitize_html]).to_html)
      .to eq('<pre><code>1 &lt; 2</code></pre>')
  end

  it 'does not create an HTML tag when removing markup after a lone less-than sign' do
    input = '<notextile><<foo>img src=x onerror=alert(1)></notextile>'
    expect(RedCloth.new(input, [:sanitize_html]).to_html)
      .to eq('&lt;img src=x onerror=alert(1)>')
  end

  it 'renders each unterminated notextile opener once' do
    input = 'p. ' + '<notextile> ' * 100
    expected = '<p>' + ('&lt;notextile&gt; ' * 100).rstrip + '</p>'
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq(expected)
  end

  ['<!-- ', '<script> '].each do |opener|
    it "renders repeated unclosed #{opener.strip.inspect} openers without rescanning the suffix", :parser_performance do
      expect_rendering_to_scale([:filter_html]) { |scale| 'p. ' + opener * (1_000 * scale) }
    end
  end

  it 'does not repeatedly scan malformed script openers before a closing tag', :parser_performance do
    expect_rendering_to_scale([:filter_html]) { |scale| 'p. ' + '<script ' * (1_000 * scale) + '</script>' }
  end

  it 'does not repeatedly scan unclosed bracketed inline code', :parser_performance do
    expect_rendering_to_scale([:filter_html]) { |scale| 'p. ' + '[@ ' * (1_000 * scale) }
  end

  it 'trims long runs of unmatched URL parentheses without rescanning the link', :parser_performance do
    url = '"link":https://example.test/page'
    input, output = expect_rendering_to_scale([:filter_html]) { |scale| url + ')' * (1_000 * scale) }

    expect(output).to eq(%(<p><a href="https://example.test/page">link</a>#{input[url.length..-1]}</p>))
  end

  it 'sanitizes repeated incomplete tags without repeated suffix scans', :parser_performance do
    expect_rendering_to_scale([:sanitize_html]) { |scale| '<a ' * (1_000 * scale) }
  end
end
