require File.dirname(__FILE__) + '/../spec_helper'
require 'benchmark'

describe 'rendering untrusted Textile' do
  it 'keeps a raw pre block without its input attributes when filtering HTML' do
    input = %q{<pre tabindex="0" autofocus onfocus="alert(1)">example</pre>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<pre>example</pre>')
  end

  it 'keeps a raw inline code element without its input attributes when filtering HTML' do
    input = %q{p. <code tabindex="0" autofocus onfocus="alert(1)">example</code>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<p><code>example</code></p>')
  end

  it 'filters inline code attributes in lite mode' do
    input = %q{<code onfocus="alert(1)">example</code>}
    expect(RedCloth.new(input, [:filter_html, :lite_mode]).to_html).to eq('<code>example</code>')
  end

  it 'filters the optional raw code tag inside a pre block' do
    input = %q{<pre><code onfocus="alert(1)">example</code></pre>}
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<pre><code>example</code></pre>')
  end

  it 'escapes raw HTML in double-equals spans when filtering HTML' do
    input = '==<script>alert(1)</script>=='
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq('<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>')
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
      input = 'p. ' + opener * 12_000
      elapsed = Benchmark.realtime { RedCloth.new(input, [:filter_html]).to_html }
      expect(elapsed).to be < 1
    end
  end

  it 'does not repeatedly scan malformed script openers before a closing tag', :parser_performance do
    input = 'p. ' + '<script ' * 10_000 + '</script>'
    elapsed = Benchmark.realtime { RedCloth.new(input, [:filter_html]).to_html }
    expect(elapsed).to be < 1
  end

  it 'does not repeatedly scan unclosed bracketed inline code', :parser_performance do
    input = 'p. ' + '[@ ' * 8_000
    elapsed = Benchmark.realtime { RedCloth.new(input, [:filter_html]).to_html }
    expect(elapsed).to be < 1
  end

  it 'sanitizes repeated incomplete tags without repeated suffix scans', :parser_performance do
    input = '<a ' * 10_000
    elapsed = Benchmark.realtime { RedCloth.new(input, [:sanitize_html]).to_html }
    expect(elapsed).to be < 1
  end
end
