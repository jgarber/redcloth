require 'spec_helper'

RSpec.describe 'HTML endnotes' do
  it 'numbers notes by first citation and links each occurrence back from the list' do
    textile = <<~TEXTILE.chomp
      Ice is cold.[#cold] Potatoes are hot.[#hot] So is the sun.[#hot]

      note#hot. *Ouch.*

      note#cold. Brrr.

      notelist.
    TEXTILE

    expect(RedCloth.new(textile).to_html).to eq(<<~HTML.chomp)
      <p>Ice is cold.<sup id="noteref-1-1"><a href="#note-1">1</a></sup> Potatoes are hot.<sup id="noteref-2-1"><a href="#note-2">2</a></sup> So is the sun.<sup id="noteref-2-2"><a href="#note-2">2</a></sup></p>
      <ol>
      \t<li id="note-1"><sup><a href="#noteref-1-1">a</a></sup> Brrr.</li>
      \t<li id="note-2"><sup><a href="#noteref-2-1">a</a></sup> <sup><a href="#noteref-2-2">b</a></sup> <strong>Ouch.</strong></li>
      </ol>
    HTML
  end

  it 'resolves forward references, link aliases, and backlink settings in one document' do
    textile = <<~TEXTILE
      notelist:1^+.

      ["Oranges":https://example.com][#fruit] and "apples":fruit [(source)#fruit!]. Pears[#pears].

      note#fruit*. A source. See also [#pears].
      note#pears!. Another source.

      note#unused. Uncited.

      [fruit]https://example.com
    TEXTILE

    document = RedCloth.new(textile)
    html = document.to_html
    expect(html).to start_with(<<~HTML.chomp)
      <ol>
      \t<li id="note-1"><sup><a href="#noteref-1-1">1</a></sup> <sup><a href="#noteref-1-2">2</a></sup> A source. See also <sup id="noteref-2-2"><a href="#note-2">2</a></sup>.</li>
      \t<li id="note-2">Another source.</li>
      \t<li>Uncited.</li>
      </ol>
    HTML
    expect(html).to include('<a href="https://example.com">Oranges</a><sup id="noteref-1-1">')
    expect(html).to include('<a href="https://example.com">apples</a> <sup id="noteref-1-2" class="source">1</sup>')
    expect(document.to_html).to eq(html)
  end

  it 'increments a Unicode backlink character in the native scanner' do
    skip 'The pure-Ruby scanner does not read multibyte UTF-8 input' if RedCloth::EXTENSION_LANGUAGE == 'Ruby'

    html = RedCloth.new("One[#x], two[#x].\n\nnote#x. Source\n\nnotelist:α.").to_html
    expect(html).to include('href="#noteref-1-1">α</a>', 'href="#noteref-1-2">β</a>')
  end

  it 'preserves literal endnote syntax in inline code and notextile' do
    textile = "@[#code]@ ==[#plain]==\n\nnotextile. note#plain. Literal\n\nnotelist."
    expect(RedCloth.new(textile).to_html).to eq(
      "<p><code>[#code]</code> [#plain]</p>\nnote#plain. Literal\n"
    )
    expect(RedCloth.new('[#plain]', [:lite_mode]).to_html).to eq('[#plain]')
  end
end
