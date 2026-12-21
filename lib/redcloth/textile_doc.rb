module RedCloth
  class TextileDoc < String
    HTML_RENDER_OPTIONS = [:html5, :align_classes].freeze
    private_constant :HTML_RENDER_OPTIONS

    #
    # Accessors for setting security restrictions.
    #
    # This is a nice thing if you're using RedCloth for
    # formatting in public places (e.g. Wikis) where you
    # don't want users to abuse HTML for bad things.
    #
    # With +:filter_html+, raw HTML is escaped except for supported
    # preformatted markup. Paired <tt>\<code>...\</code></tt> tags mark
    # literal code like <tt>@...@</tt>. RedCloth keeps the code element
    # and strips its input attributes. An unmatched code opener is escaped.
    # Alternatively, if +:sanitize_html+ is set, 
    # HTML can pass through the Textile processor but
    # unauthorized tags and attributes will be removed.
    #
    # If +:filter_styles+ is set, it will also disable
    # the style markup specifier. ('{color: red}')
    #
    # If +:filter_classes+ is set, it will also disable
    # class attributes. ('!(classname)image!')
    #
    # If +:filter_ids+ is set, it will also disable
    # id attributes. ('!(classname#id)image!')
    #
    attr_accessor :filter_html, :sanitize_html, :filter_styles, :filter_classes, :filter_ids

    #
    # Deprecated accessor for toggling hard breaks.
    #
    # Traditional RedCloth converted single newlines
    # to HTML break tags, but later versions required
    # +:hard_breaks+ be set to enable this behavior.
    # +:hard_breaks+ is once again the default.
    #
    attr_accessor :hard_breaks

    # Accessor for toggling lite mode.
    #
    # In lite mode, block-level rules are ignored.  This means
    # that tables, paragraphs, lists, and such aren't available.
    # Only the inline markup for bold, italics, entities and so on.
    #
    #   r = RedCloth.new( "And then? She *fell*!", [:lite_mode] )
    #   r.to_html
    #   #=> "And then? She <strong>fell</strong>!"
    #
    attr_accessor :lite_mode

    #
    # Accessor for toggling span caps.
    #
    # Textile places `span' tags around capitalized
    # words by default, but this wreaks havoc on Wikis.
    # If +:no_span_caps+ is set, this will be
    # suppressed.
    #
    attr_accessor :no_span_caps

    # Keep straight quotes and apostrophes when rendering HTML.
    attr_accessor :no_smart_quotes

    # Skip dimension sign and prime conversions in measurements.
    attr_accessor :no_dimension_signs

    # Generate unique IDs for HTML headings without explicit IDs.
    #
    #   RedCloth.new("h2. Getting started", [:auto_heading_ids]).to_html
    #   #=> '<h2 id="getting-started">Getting started</h2>'
    attr_accessor :auto_heading_ids

    # Emit <tt>align-left</tt>, <tt>align-right</tt>, and <tt>align-center</tt>
    # classes on aligned images. The surrounding stylesheet supplies the
    # alignment rules.
    attr_writer :align_classes

    # Returns a new RedCloth object, based on _string_, observing 
    # any _restrictions_ specified.
    #
    #   r = RedCloth.new( "h1. A *bold* man" )
    #     #=> "h1. A *bold* man"
    #   r.to_html
    #     #=>"<h1>A <b>bold</b> man</h1>"
    #
    def initialize( string, restrictions = [] )
      restrictions.each { |r| method("#{r}=").call( true ) }
      super( string )
    end

    #
    # Render Textile acronyms as <tt>abbr</tt> in HTML5 output.
    attr_writer :html5

    # Generates HTML from the Textile contents. Pass +:html5+ to render
    # Textile acronyms as <tt>abbr</tt> or +:align_classes+ to emit image
    # alignment classes. Both options apply to this call only.
    #
    #   RedCloth.new( "And then? She *fell*!" ).to_html
    #     #=>"<p>And then? She <strong>fell</strong>!</p>"
    #
    def to_html(*rules)
      options = rules & HTML_RENDER_OPTIONS
      apply_rules(rules - options)

      document = options.empty? ? self : clone
      options.each { |option| document.public_send("#{option}=", true) }
      document.to(RedCloth::Formatters::HTML)
    end

    #
    # Generates LaTeX from the Textile contents.
    #
    #   RedCloth.new( "And then? She *fell*!" ).to_latex
    #     #=> "And then? She \\textbf{fell}!\n\n"
    #
    def to_latex( *rules )
      apply_rules(rules)
  
      to(RedCloth::Formatters::LATEX)
    end

    private

    def embedded_div_enabled?
      false
    end

    def endnotes_enabled?
      false
    end

    def finish_transform(text)
      text
    end

    def apply_rules(rules)
      rules.each do |r|
        method(r).call(self) if self.respond_to?(r)
      end
    end
  end
end
