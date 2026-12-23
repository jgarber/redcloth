require 'strscan'
require_relative 'endnotes'

module RedCloth::Formatters::HTML
  include RedCloth::Formatters::Base
  include RedCloth::Formatters::Endnotes
  
  [:p, :pre, :div].each do |m|
    define_method(m) do |opts|
      "<#{m}#{pba(opts)}>#{opts[:text]}</#{m}>\n"
    end
  end
  
  [:h1, :h2, :h3, :h4, :h5, :h6].each do |m|
    define_method(m) do |opts|
      placeholder = heading_id_placeholder(opts[:text]) if auto_heading_ids && !filter_ids && !opts[:id]
      "<#{m}#{pba(opts)}#{placeholder}>#{opts[:text]}</#{m}>\n"
    end
  end

  [:strong, :code, :em, :i, :b, :ins, :sup, :sub, :span, :cite].each do |m|
    define_method(m) do |opts|
      opts[:block] = true
      "<#{m}#{pba(opts)}>#{opts[:text]}</#{m}>"
    end
  end
  
  def hr(opts)
    "<hr#{pba(opts)} />\n"
  end
  
  def acronym(opts)
    opts[:block] = true
    tag = @html5 ? 'abbr' : 'acronym'
    "<#{tag}#{pba(opts)}>#{caps(:text => opts[:text])}</#{tag}>"
  end
  
  def caps(opts)
    if no_span_caps
      opts[:text]
    else
      opts[:class] = 'caps'
      span(opts)
    end
  end
  
  def del(opts)
    opts[:block] = true
    "<del#{pba(opts)}>#{opts[:text]}</del>"
  end
  
  [:ol, :ul].each do |m|
    define_method("#{m}_open") do |opts|
      opts[:block] = true
      "#{"\n" if opts[:nest] > 1}#{"\t" * (opts[:nest] - 1)}<#{m}#{pba(opts)}>\n"
    end
    define_method("#{m}_close") do |opts|
      "#{"\t" * (opts[:nest] - 1)}</#{m}>#{"\n" if opts[:nest] <= 1}"
    end
  end
  
  def li_open(opts)
    "#{"\t" * opts[:nest]}<li#{pba(opts)}>#{opts[:text]}"
  end
  
  def li_close(opts=nil)
    "</li>\n"
  end
  
  def dl_open(opts)
    opts[:block] = true
    "<dl#{pba(opts)}>\n"
  end
  
  def dl_close(opts=nil)
    "</dl>\n"
  end
  
  [:dt, :dd].each do |m|
    define_method(m) do |opts|
      "\t<#{m}#{pba(opts)}>#{opts[:text]}</#{m}>\n"
    end
  end
  
  def td(opts)
    tdtype = opts[:th] ? 'th' : 'td'
    "\t\t<#{tdtype}#{pba(opts)}>#{opts[:text]}</#{tdtype}>\n"
  end
  
  def tr_open(opts)
    "\t<tr#{pba(opts)}>\n"
  end
  
  def tr_close(opts)
    "\t</tr>\n"
  end
  
  def table_open(opts)
    "<table#{pba(opts)}>\n"
  end
  
  def table_close(opts)
    "</table>\n"
  end
  
  def bc_open(opts)
    opts[:block] = true
    "<pre#{pba(opts)}>"
  end
  
  def bc_close(opts)
    "</pre>\n"
  end
  
  def bq_open(opts)
    opts[:block] = true
    cite = opts[:cite] ? " cite=\"#{ escape_attribute opts[:cite] }\"" : ''
    "<blockquote#{cite}#{pba(opts)}>\n"
  end
  
  def bq_close(opts)
    "</blockquote>\n"
  end
  
  UNSAFE_LINK_SCHEME = /\A\s*(?:javascript|data):/i
  private_constant :UNSAFE_LINK_SCHEME

  def link(opts)
    if (filter_html || sanitize_html) && opts[:href] =~ UNSAFE_LINK_SCHEME
      opts[:name]
    else
      "<a href=\"#{escape_attribute opts[:href]}\"#{pba(opts)}>#{opts[:name]}</a>"
    end
  end
  
  def image(opts)
    if (filter_html || sanitize_html) && ( opts[:src] =~ /^\s*javascript:/i || opts[:href] =~ UNSAFE_LINK_SCHEME )
      escape_pre(opts[:title])
    else
      alignment = opts.delete(:align)
      if @align_classes && alignment
        opts[:class] = [opts[:class], "align-#{alignment}"].compact.join(' ')
      end
      opts[:alt] = opts[:title]
      img = "<img src=\"#{escape_attribute opts[:src]}\"#{pba(opts)} alt=\"#{escape_attribute opts[:alt].to_s}\" />"  
      img = "<a href=\"#{escape_attribute opts[:href]}\">#{img}</a>" if opts[:href]
      img
    end
  end
  
  def footno(opts)
    opts[:id] ||= opts[:text]
    %Q{<sup class="footnote" id=\"fnr#{opts[:id]}\"><a href=\"#fn#{opts[:id]}\">#{opts[:text]}</a></sup>}
  end
  
  def fn(opts)
    no = opts[:id]
    opts[:id] = "fn#{no}"
    opts[:class] = ["footnote", opts[:class]].compact.join(" ")
    "<p#{pba(opts)}><a href=\"#fnr#{no}\"><sup>#{no}</sup></a> #{opts[:text]}</p>\n"
  end

  def snip(opts)
    "<pre#{pba(opts)}><code>#{opts[:text]}</code></pre>\n"
  end
  
  def quote1(opts)
    return "'#{opts[:text]}'" if no_smart_quotes

    "&#8216;#{opts[:text]}&#8217;"
  end
  
  def quote2(opts)
    return %("#{opts[:text]}") if no_smart_quotes

    "&#8220;#{opts[:text]}&#8221;"
  end
  
  def multi_paragraph_quote(opts)
    return %("#{opts[:text]}) if no_smart_quotes

    "&#8220;#{opts[:text]}"
  end
  
  def ellipsis(opts)
    "#{opts[:text]}&#8230;"
  end
  
  def emdash(opts)
    "&#8212;"
  end
  
  def endash(opts)
    " &#8211; "
  end
  
  def arrow(opts)
    "&#8594;"
  end
  
  def dim(opts)
    return opts[:text] if no_dimension_signs

    opts[:text].gsub!('x', '&#215;')
    opts[:text].gsub!("'", '&#8242;')
    opts[:text].gsub!('"', '&#8243;')
    opts[:text]
  end
  
  def trademark(opts)
    "&#8482;"
  end
  
  def registered(opts)
    "&#174;"
  end
  
  def copyright(opts)
    "&#169;"
  end
  
  def entity(opts)
    "&#{opts[:text]};"
  end
  
  def amp(opts)
    "&amp;"
  end
  
  def gt(opts)
    "&gt;"
  end
  
  def lt(opts)
    "&lt;"
  end
  
  def br(opts)
    if hard_breaks == false
      "\n"
    else
      "<br#{pba(opts)} />\n"
    end
  end
  
  def quot(opts)
    "&quot;"
  end
  
  def squot(opts)
    return "'" if no_smart_quotes

    "&#8217;"
  end
  
  def apos(opts)
    "&#39;"
  end
  
  def html(opts)
    "#{opts[:text]}\n"
  end
  
  def html_block(opts)
    inline_html(:text => "#{opts[:indent_before_start]}#{opts[:start_tag]}#{opts[:indent_after_start]}") + 
    "#{opts[:text]}" +
    inline_html(:text => "#{opts[:indent_before_end]}#{opts[:end_tag]}#{opts[:indent_after_end]}")
  end
  
  def notextile(opts)
    if filter_html
      html_esc(opts[:text], :html_escape_preformatted)
    else
      super
    end
  end
  
  def inline_html(opts)
    if filter_html
      html_esc(opts[:text], :html_escape_preformatted)
    else
      "#{opts[:text]}" # nil-safe
    end
  end
  
  def ignored_line(opts)
    opts[:text] + "\n"
  end

  def raw_preformatted(opts)
    return opts[:text] unless filter_html

    scanner = StringScanner.new(opts[:text])
    output = opts[:text].byteslice(0, 0)
    while (prefix = scanner.scan_until(/(?=<)/))
      output << prefix
      tag = scanner.scan_until(/>/)
      return output << escape_pre(scanner.rest) unless tag

      name = tag[/\A<(pre|code)(?=[\s\/>])/, 1]
      output << (name ? "<#{name}>" : escape_pre(tag))
    end
    output << scanner.rest
  end
  
private

  def embedded_div_enabled?
    !filter_html
  end

  def pba(opts)
    # The block scanner supplies a paragraph float for leading aligned images.
    opts.delete(:float) if @align_classes
    super
  end

  def format_endnote_reference(number, id, destination, options)
    attributes = endnote_attributes(options, id)
    text = destination ? %(<a href="##{destination}">#{number}</a>) : number
    "<sup#{attributes}>#{text}</sup>"
  end

  def format_endnote_list(items, options)
    "<ol#{endnote_attributes(options, nil)}>\n#{items.join}</ol>"
  end

  def format_endnote_item(body, id, options)
    "\t<li#{endnote_attributes(options, id)}>#{body}</li>\n"
  end

  def format_endnote_backlink(id, character)
    %(<sup><a href="##{id}">#{character}</a></sup> )
  end

  def endnote_attributes(options, id)
    attributes = options.dup
    attributes.delete(:id) if id || options[:label]
    id ? %( id="#{id}"#{pba(attributes)}) : pba(attributes)
  end

  # escapement for regular HTML (not in PRE tag)
  def escape(text)
    html_esc(text)
  end

  # escapement for HTML in a PRE tag
  def escape_pre(text)
    html_esc(text, :html_escape_preformatted)
  end
  
  # escaping for HTML attributes
  def escape_attribute(text)
    html_esc(text, :html_escape_attributes)
  end
  
  def heading_id_placeholder(text)
    @heading_ids ||= begin
      require_relative 'heading_ids'
      HeadingIds.new
    end
    @heading_ids.placeholder(text_without_endnotes(text))
  end

  def finish_transform(text)
    html = super
    @heading_ids ? @heading_ids.apply(html) : html
  end

  def after_transform(text)
    text.chomp!
  end
  
  
  def before_transform(text)
    clean_html(text) if sanitize_html
  end
  
  # HTML cleansing stuff
  BASIC_TAGS = {
      'a' => ['href', 'title'],
      'img' => ['src', 'alt', 'title'],
      'br' => [],
      'i' => nil,
      'u' => nil, 
      'b' => nil,
      'pre' => nil,
      'kbd' => nil,
      'code' => ['lang'],
      'cite' => nil,
      'strong' => nil,
      'em' => nil,
      'ins' => nil,
      'sup' => nil,
      'sub' => nil,
      'del' => nil,
      'table' => nil,
      'tr' => nil,
      'td' => ['colspan', 'rowspan'],
      'th' => nil,
      'ol' => ['start'],
      'ul' => nil,
      'li' => nil,
      'p' => nil,
      'h1' => nil,
      'h2' => nil,
      'h3' => nil,
      'h4' => nil,
      'h5' => nil,
      'h6' => nil, 
      'blockquote' => ['cite'],
      'notextile' => nil
  }
  
  # Clean unauthorized tags.
  def clean_html(text, allowed_tags = BASIC_TAGS)
    text.gsub!(/<!\[CDATA\[/, '')
    # Visit each candidate once. A new '<' ends an incomplete candidate.
    text.gsub!(/<(?:[^<>"']++|"[^"<]*+"|'[^'<]*+')*+>?/) do |candidate|
      # The renderer escapes text. Escape ambiguous openers here so removing
      # a later tag cannot join a lone '<' to the text that follows it.
      next candidate if candidate.match?(/\A<[^A-Za-z!?\/<\x00]/)

      tag = /\A<(\/?)([A-Za-z][A-Za-z0-9:_-]*)(?=[ \t\n\f\/>])(.*)>\z/m.match(candidate)
      next candidate.gsub('<', '&lt;') unless tag

      name = tag[2].downcase
      next(block_given? ? yield(candidate) : '') unless allowed_tags.key?(name)
      next "</#{name}>" unless tag[1].empty?

      tail = tag[3]
      closing_slash = tail[/[ \t\n\f]?\/\z/].to_s
      attributes = sanitize_attributes(tail, allowed_tags[name])
      "<#{name}#{attributes}#{closing_slash}>"
    end
  end

  def sanitize_attributes(text, allowed)
    return '' unless allowed && !allowed.empty?

    scanner = StringScanner.new(text)
    attributes = {}
    while scanner.skip(/[ \t\n\f]+/) && scanner.scan(/[^ \t\n\f\/="'<>]+/)
      name = scanner.matched.downcase
      next unless scanner.skip(/[ \t\n\f]*=[ \t\n\f]*/)

      if scanner.scan(/"([^"]*)"|'([^']*)'|([^ \t\n\f"'<>]+)/)
        attributes[name] ||= scanner[1] || scanner[2] || scanner[3]
      else
        break
      end
    end

    allowed.map do |name|
      value = attributes[name]
      next if value.nil?
      next if %w[href src].include?(name) && value !~ /\A(?:https?|ftp):/i

      # Existing character references stay intact inside the quoted value.
      escaped = value.gsub(/["<>]/, '"' => '&quot;', '<' => '&lt;', '>' => '&gt;')
      " #{name}=\"#{escaped}\""
    end.join
  end
end
