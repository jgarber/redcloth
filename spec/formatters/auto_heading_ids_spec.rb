require 'spec_helper'

RSpec.describe 'automatic HTML heading IDs' do
  def render(text)
    RedCloth.new(text, [:auto_heading_ids]).to_html
  end

  it 'is opt-in and can be enabled through the document accessor' do
    doc = RedCloth.new("h2. Installation")
    expect(doc.to_html).to eq("<h2>Installation</h2>")
    doc.auto_heading_ids = true
    expect(doc.to_html).to eq('<h2 id="installation">Installation</h2>')
  end

  it 'uses GitHub-style slugs from heading text while retaining inline formatting' do
    input = 'h2(guide). 1. *Install* "the gem":/install_v2!  API_v2'
    expect(render(input)).to eq(
      '<h2 class="guide" id="1-install-the-gem--api_v2">1. <strong>Install</strong> <a href="/install_v2">the gem</a>!  API_v2</h2>'
    )
  end

  it 'keeps Unicode letters and combining marks and uses emoji aliases like Pandoc GFM' do
    input = "h3. Café Θ Cafe\u0301 🚀 &eacute;"
    expect(render(input)).to eq("<h3 id=\"café-θ-cafe\u0301-rocket-é\">Café Θ Cafe\u0301 🚀 &eacute;</h3>")
  end

  it 'allocates suffixes across heading levels, including collisions with an existing suffixed slug' do
    doc = RedCloth.new("h1. Intro\n\nh2. Intro-1\n\nh2. Intro\n\nh3. Intro", [:auto_heading_ids])
    expected = <<~HTML.chomp
      <h1 id="intro">Intro</h1>
      <h2 id="intro-1">Intro-1</h2>
      <h2 id="intro-2">Intro</h2>
      <h3 id="intro-3">Intro</h3>
    HTML
    expect(doc.to_html).to eq(expected)
    expect(doc.to_html).to eq(expected)
  end

  it 'preserves explicit IDs and reserves later IDs before assigning generated ones' do
    input = <<~TEXTILE
      h1. Intro

      h2(#intro-1). Different title

      h3(#intro). Another title

      p(#intro-2). Another anchor

      h4. Intro

      <div id='intro-3'></div>
    TEXTILE
    expect(render(input)).to include('<h1 id="intro-4">Intro</h1>', '<h2 id="intro-1">Different title</h2>',
                                    '<h3 id="intro">Another title</h3>', '<h4 id="intro-5">Intro</h4>')
  end

  it 'ignores ID-looking text inside comments or attributes' do
    input = <<~TEXTILE
      <!-- <h2 id="intro">A comment</h2> -->

      <p title='id="intro"'>A tooltip</p>

      h2. Intro
    TEXTILE
    expect(render(input)).to include('<h2 id="intro">Intro</h2>')
  end

  it 'gives punctuation-only headings a usable fallback and honors filter_ids' do
    input = "h1. !!!\n\nh2. ???\n\nh3(#explicit). Heading"
    expect(render(input)).to eq("<h1 id=\"section\">!!!</h1>\n<h2 id=\"section-1\">???</h2>\n<h3 id=\"explicit\">Heading</h3>")
    expect(RedCloth.new(input, [:auto_heading_ids, :filter_ids]).to_html).to eq(
      "<h1>!!!</h1>\n<h2>???</h2>\n<h3>Heading</h3>"
    )
  end

  it 'stays stable through link alias rescans and ignores note references in the slug' do
    input = <<~TEXTILE
      h1. "Install":docs [#note]

      h2. Install

      [docs]/install

      note#note. A note.

      notelist.
    TEXTILE
    html = render(input)
    expect(html).to include('<h1 id="install"><a href="/install">Install</a> <sup', '<h2 id="install-1">Install</h2>')
  end

  it 'leaves raw and literal headings alone and has no effect on LaTeX output' do
    input = "<h1>Raw</h1>\n\nbc. h1. Code\n\nh1. Textile"
    expect(render(input)).to include('<h1>Raw</h1>', "<pre><code>\nh1. Code</code></pre>", '<h1 id="textile">Textile</h1>')
    expect(RedCloth.new(input, [:auto_heading_ids]).to_latex).to eq(RedCloth.new(input).to_latex)
  end
end
