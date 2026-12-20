# frozen_string_literal: true

require 'cgi'
require 'erb'
require 'fileutils'
require 'pathname'
require_relative '../../lib/redcloth'

abort "Expected the checkout's native RedCloth extension" unless RedCloth::EXTENSION_LANGUAGE == 'C'

class Manual
  SOURCE_DIR = Pathname.new(__dir__)

  CHAPTERS = %w[
    textile
    writing-paragraph-text
    page-layout
    phrase-modifiers
    attributes
    html-integration-and-escapement
  ].freeze

  def initialize(output)
    @output = output
  end

  def build
    CHAPTERS.each do |chapter|
      @page = Pathname.new(chapter == 'textile' ? 'textile' : "textile/#{chapter}")
      @site_root = Pathname.new('.').relative_path_from(@page)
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

  def example(name, options: [])
    textile = (SOURCE_DIR / "examples/#{name}.textile").read(encoding: 'UTF-8')
    html = RedCloth.new(textile, options).to_html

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
