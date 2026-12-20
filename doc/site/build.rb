# frozen_string_literal: true

require 'cgi'
require 'erb'
require 'fileutils'
require 'pathname'
require_relative '../../lib/redcloth'

abort "Expected the checkout's native RedCloth extension" unless RedCloth::EXTENSION_LANGUAGE == 'C'

class Manual
  SOURCE_DIR = Pathname.new(__dir__)

  CAPTURES = {
    'textile' => '20170215134449/http://redcloth.org/textile',
    'writing-paragraph-text' => '20170121050529/http://redcloth.org:80/textile/writing-paragraph-text/',
    'page-layout' => '20161126144416/http://redcloth.org:80/textile/page-layout',
    'phrase-modifiers' => '20161127174109/http://redcloth.org:80/textile/phrase-modifiers',
    'attributes' => '20161210115725/http://redcloth.org:80/textile/attributes',
    'html-integration-and-escapement' => '20161212080923/http://redcloth.org:80/textile/html-integration-and-escapement'
  }.freeze

  def initialize(output)
    @output = output
  end

  def build
    CAPTURES.each do |chapter, capture|
      @page = Pathname.new(chapter == 'textile' ? 'textile' : "textile/#{chapter}")
      @site_root = Pathname.new('.').relative_path_from(@page)
      @archive_url = "https://web.archive.org/web/#{capture}"
      @contents = render('contents.html.erb')
      @chapter = render("chapters/#{chapter}.html.erb")
      write(@page / 'index.html', render('layout.html.erb'))
    end

    write('index.html', render('index.html.erb'))
    FileUtils.cp_r(SOURCE_DIR / 'assets', @output)
  end

  private

  def render(path)
    template = ERB.new((SOURCE_DIR / path).read(encoding: 'UTF-8'))
    template.filename = path
    template.result(binding)
  end

  def write(path, contents)
    destination = @output / path
    destination.dirname.mkpath
    destination.write(contents)
  end

  def chapter_url(chapter)
    target = chapter == 'textile' ? Pathname.new('textile') : Pathname.new("textile/#{chapter}")
    "#{target.relative_path_from(@page)}/"
  end

  def example(name)
    textile = (SOURCE_DIR / "examples/#{name}.textile").read(encoding: 'UTF-8')
    html = RedCloth.new(textile).to_html

    <<~HTML
      <div class="example">
        <div class="example-source">
          <p class="example-label">Textile</p>
          <pre><code>#{CGI.escapeHTML(textile)}</code></pre>
        </div>
        <div class="example-result">
          <p class="example-label">Rendered output</p>
          <div class="example-preview">#{html}</div>
        </div>
        <details class="example-html">
          <summary>Show HTML</summary>
          <pre><code>#{CGI.escapeHTML(html)}</code></pre>
        </details>
      </div>
    HTML
  end
end

output = Pathname.new(ARGV.fetch(0, File.expand_path('../../tmp/textile-site', __dir__)))
Manual.new(output).build
puts "Built the Textile manual in #{output}"
