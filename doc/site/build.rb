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
      Pathname.new(slug == 'index' ? '.' : slug)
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
    project_links = render('project-links.html.erb', version: RedCloth::VERSION.to_s)

    @chapters.each do |chapter|
      write(chapter.route / 'index.html', render(
        'layout.html.erb',
        chapter: chapter,
        content: render_chapter(chapter),
        chapters: @chapters,
        introduction: @introduction,
        project_links: project_links,
        site_root: Pathname.new('.').relative_path_from(chapter.route)
      ))

      legacy_route = Pathname.new('textile') / chapter.route
      write(legacy_route / 'index.html', render(
        'redirect.html.erb', destination: "#{chapter.route.relative_path_from(legacy_route)}/"
      ))
    end
    FileUtils.cp_r(SOURCE_DIR / 'assets', @output)
    wasm_assets = SOURCE_DIR / '../../tmp/textile-wasm/assets'
    abort 'Run sh doc/site/wasm/build.sh to build the Try RedCloth assets' unless
      %w[redcloth.wasm.gz ruby-wasm-wasi.js].all? { |name| (wasm_assets / name).file? }
    FileUtils.cp_r(wasm_assets.children, @output / 'assets/try-redcloth')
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
    example = ->(name, options: []) do
      input = (SOURCE_DIR / "examples/#{chapter.slug}/#{name}.textile").read(encoding: 'UTF-8')
      passthrough(render_example(input, "#{chapter.slug}-#{name}", options))
    end
    anchors = ->(*ids) do
      passthrough(ids.map { |id| %(<span id="#{CGI.escapeHTML(id)}"></span>) }.join)
    end

    try_redcloth = -> do
      input = <<~TEXTILE.chomp
        h2. Hello, world!

        This is *Textile* rendered by "RedCloth":https://github.com/jgarber/redcloth
      TEXTILE
      passthrough(render_example(input, 'try-redcloth', []))
    end

    textile = render(chapter.file, source: chapter.textile, example: example, anchors: anchors, try_redcloth: try_redcloth)
    RedCloth.new(textile, [:no_span_caps]).to_html
  end

  def passthrough(html)
    "<notextile>#{html}</notextile>"
  end

  def render_example(textile, name, options)
    html = RedCloth.new(textile, options).to_html
    render('example.html.erb', name: name, textile: textile, html: html, options: options)
  end
end

output = Pathname.new(ARGV.fetch(0, File.expand_path('../../tmp/textile-site', __dir__)))
Manual.new(output).build
puts "Built the Textile manual in #{output}"
