# frozen_string_literal: true

require 'cgi'
require 'erb'
require 'fileutils'
require 'pathname'
require_relative '../../lib/redcloth'

abort "Expected the checkout's native RedCloth extension" unless RedCloth::EXTENSION_LANGUAGE == 'C'

class Manual
  SOURCE_DIR = Pathname.new(__dir__)

  Chapter = Struct.new(:slug, :title, :textile, :file, keyword_init: true) do
    def route
      Pathname.new(slug == 'index' ? 'textile' : "textile/#{slug}")
    end

    def sections
      textile.scan(/^h3\(#([a-z0-9_-]+)\)\. (.+)$/)
    end
  end

  def initialize(output)
    @output = output
    @chapters = SOURCE_DIR.glob('chapters/*.textile.erb').sort.map do |file|
      slug = file.basename('.textile.erb').to_s[/\A\d+-([a-z0-9-]+)\z/, 1]
      textile = file.read(encoding: 'UTF-8')
      title = textile.lines.first.to_s[/\Ah2\. (.+)$/, 1]
      abort "Expected a numbered chapter filename and an opening h2. title in #{file}" unless slug && title

      Chapter.new(slug: slug, title: title, textile: textile, file: file)
    end

    @introduction = @chapters.find { |chapter| chapter.slug == 'index' }
    abort 'Expected exactly one file per chapter slug, including index' unless
      @introduction && @chapters.map(&:slug).uniq.length == @chapters.length
  end

  def build
    @chapters.each do |chapter|
      write(chapter.route / 'index.html', render(
        'layout.html.erb',
        chapter: chapter,
        content: render_chapter(chapter),
        chapters: @chapters,
        introduction: @introduction,
        site_root: Pathname.new('.').relative_path_from(chapter.route)
      ))
    end

    write('index.html', render('index.html.erb'))
    FileUtils.cp_r(SOURCE_DIR / 'assets', @output)
  end

  private

  def render(template, source: nil, **locals)
    path = SOURCE_DIR / template
    erb = ERB.new(source || path.read(encoding: 'UTF-8'), trim_mode: '-')
    erb.filename = path.to_s
    erb.result_with_hash(locals)
  end

  def write(path, contents)
    destination = @output / path
    destination.dirname.mkpath
    destination.write(contents)
  end

  def render_chapter(chapter)
    fragments = []
    insert = ->(html) do
      fragments << html
      "p(manual-fragment). #{fragments.length}"
    end
    example = ->(name, options: []) { insert.call(render_example(chapter.slug, name, options)) }
    anchors = ->(*ids) do
      insert.call(ids.map { |id| %(<span id="#{CGI.escapeHTML(id)}"></span>) }.join)
    end

    textile = render(chapter.file, source: chapter.textile, example: example, anchors: anchors)
    html = RedCloth.new(textile, [:no_span_caps]).to_html

    # Insert generated HTML after the Textile pass so RedCloth does not reformat it.
    next_fragment = 0
    output = html.gsub(%r{<p class="manual-fragment">(\d+)</p>}) do
      next_fragment += 1
      abort "Unexpected HTML fragment in #{chapter.file}" unless Regexp.last_match(1).to_i == next_fragment
      fragments.fetch(next_fragment - 1)
    end
    abort "Expected each ERB helper on its own line with blank lines around it in #{chapter.file}" unless
      next_fragment == fragments.length

    output
  end

  def render_example(chapter, name, options)
    textile = (SOURCE_DIR / "examples/#{chapter}/#{name}.textile").read(encoding: 'UTF-8')
    html = RedCloth.new(textile, options).to_html
    render('example.html.erb', textile: textile, html: html)
  end
end

output = Pathname.new(ARGV.fetch(0, File.expand_path('../../tmp/textile-site', __dir__)))
Manual.new(output).build
puts "Built the Textile manual in #{output}"
