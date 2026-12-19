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

  it 'renders each unterminated notextile opener once' do
    input = 'p. ' + '<notextile> ' * 100
    expected = '<p>' + ('&lt;notextile&gt; ' * 100).rstrip + '</p>'
    expect(RedCloth.new(input, [:filter_html]).to_html).to eq(expected)
  end

  ['<!-- ', '<script> '].each do |opener|
    it "renders repeated unclosed #{opener.strip.inspect} openers without rescanning the suffix" do
      input = 'p. ' + opener * 12_000
      elapsed = Benchmark.realtime { RedCloth.new(input, [:filter_html]).to_html }
      expect(elapsed).to be < 1
    end
  end

  it 'sanitizes repeated incomplete tags without repeated suffix scans' do
    input = '<a ' * 10_000
    elapsed = Benchmark.realtime { RedCloth.new(input, [:sanitize_html]).to_html }
    expect(elapsed).to be < 1
  end
end
