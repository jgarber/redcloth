# 
# redcloth_inline.rb.rl
# 
# Copyright (C) 2009 Jason Garber
# 

%%{

  machine redcloth_inline;
  include redcloth_common "redcloth_common.rb.rl";
  action has_ignore_end { has_ignore_end? }
  action has_acronym_end { has_terminator?(")") }
  action has_dimension { has_dimension? }
  action has_image_path { has_image_path? }
  action has_comment_end { has_terminator?("-->") }
  action has_script_end { has_terminator?("</script>") }
  action has_bracketed_code_end { has_terminator?("@]") }
  action has_phrase_end { has_phrase_end? }
  action has_bracketed_phrase_end { has_phrase_end?(true) }
  action has_cell_pre_end { @table_cell && has_terminator?("</pre>") }
  action allow_raw_code { !@textile_doc.filter_html || has_terminator?("</code>") }
  action allow_raw_code_in_pre { !@textile_doc.filter_html || code_end_in_pre? }
  include redcloth_inline "redcloth_inline.rl";

}%%
module RedCloth
  class RedclothInline < BaseScanner
    # The lookahead uses the same following characters as end_markup_phrase.
    PHRASE_BOUNDARIES = %q{ !"#$%&',-./:;=?\^`|~[]()<} + "\n"
    PHRASE_ENDS = Hash[%w{@ * + ' ? ^ ~ % -}.map do |marker|
      closer = marker == "?" ? "??" : marker
      following = "^~%-".include?(marker) ? "(?=[#{Regexp.escape(PHRASE_BOUNDARIES)}]|\\z)" : ""
      [marker, Regexp.new("[^\\s]#{Regexp.escape(closer)}#{following}")]
    end].merge("(" => /[^\s]\)!/).freeze
    BRACKETED_PHRASE_ENDS = Hash[%w{^ ~ % -}.map do |marker|
      [marker, Regexp.new("[^\\s]#{Regexp.escape(marker + "]")}")]
    end].freeze
    PHRASE_BREAK = /[\v\f\r]|(?<![ \t\n])\n\n(?![ \t\n])/
    RAW_LITERAL_OPEN = "<notextile>".freeze
    RAW_LITERAL_CLOSE = "</notextile>".freeze
    CHANGE_LITERAL_OPEN = %r{(?i:url)\([A-Za-z0-9'".\\/#?=+@_\-]+\)|<notextile>|==}

    class PhraseEnds
      def initialize(data, change)
        @data = data
        @change = change
      end

      def has_end?(pattern, position)
        if !@end || position < @start || position >= @end
          index_region(position)
        end
        # The pattern includes the final character of the body before the delimiter.
        last = @last.fetch(pattern) { @last[pattern] = @region.rindex(pattern) }
        last && @start + last > position
      end

      private

      def index_region(start)
        position = start + 1
        limit = @data.index(PHRASE_BREAK, position)
        literals = []
        while @change
          open = next_literal_open(position)
          break if !open || (limit && open >= limit)

          close = after_literal(open, limit)
          literals << [open, close] if close
          position = close || open + 1
          # A raw literal can cross a break that ends an ordinary phrase.
          limit = @data.index(PHRASE_BREAK, position) if limit && position > limit
        end
        @start = start
        @end = limit || @data.length
        # Preserve the characters just outside each body and the character
        # following the region for the end_markup_phrase check.
        @region = @data[start..@end]
        literals.each do |open, close|
          @region[(open - start + 1)...(close - start - 1)] = "x" * (close - open - 2)
        end
        @last = {}
      end

      def next_literal_open(position)
        if !@literal_from || position < @literal_from || (@literal_open && position > @literal_open)
          @literal_from = position
          match = CHANGE_LITERAL_OPEN.match(@data, position)
          while match && match[0].start_with?("u", "U")
            match = CHANGE_LITERAL_OPEN.match(@data, match.end(0))
          end
          @literal_open = match&.begin(0)
        end
        @literal_open
      end

      def after_literal(open, limit)
        if @data[open] == "<"
          after_open = open + RAW_LITERAL_OPEN.length
          @last_literal_end ||= @data.rindex(RAW_LITERAL_CLOSE) || -1
          return if after_open > @last_literal_end

          @data.index(RAW_LITERAL_CLOSE, after_open) + RAW_LITERAL_CLOSE.length
        else
          body = open + 2
          first = @data[body]
          return if !first || first.match?(/\s/)

          close = @data.index("==", body + 1)
          close + 2 if close && (!limit || close + 2 <= limit) && !@data[close - 1].match?(/\s/)
        end
      end
    end

    def self.redcloth_inline2(textile_doc, data, refs, table_cell = false, depth = 0)
      self.new.redcloth_inline(textile_doc, data, refs, table_cell, depth)
    end
    
    def has_ignore_end?
      first = @data[@p + 1]
      return false if !first || first == "\0" || first.match?(/[ \t-\r]/)

      closer = next_terminator("==", @p + 2)
      closer && !@data[closer - 1].match?(/[ \t-\r]/)
    end

    def has_dimension?
      if !@dimension_end || @p >= @dimension_end
        @dimension_end = @data.index(/[^0-9.]/, @p) || @data.length
      end
      @data[@dimension_end, 5].match?(/\A['"]?(?:x| x )[.0-9]/)
    end

    def has_image_path?
      return true if @p > 0 && ")]}".include?(@data[@p - 1])

      if !@image_end || @p < @image_start || @p >= @image_end
        @image_start = @image_end = @p
        safe = @last_safe = nil
        while (c = @data[@image_end])
          break if c.match?(/[\x00- \x7f<>"]/)
          if c == "%"
            break unless @data[@image_end, 3].match?(/%[[:xdigit:]]{2}/)
            @image_end += 3
            next
          end
          break if !safe && "/;?".include?(c)
          @last_safe = safe if c == "!" || (c == "(" && safe && has_phrase_end?(false, @image_end))
          safe = @image_end if c.match?(/[a-zA-Z0-9$_.-]/)
          @image_end += 1
        end
      end
      @last_safe && @p <= @last_safe
    end

    def has_phrase_end?(bracketed = false, position = @p)
      marker = @data[position]
      pattern = (bracketed ? BRACKETED_PHRASE_ENDS : PHRASE_ENDS)[marker]
      return false unless pattern

      if !@phrase_source_end || position >= @phrase_source_end
        @phrase_source_start = @p
        @phrase_source_end = @data.index("\0", position) || @data.length
        @phrase_source = @data[@p...@phrase_source_end]
        @phrase_ends = @change_ends = nil
      end
      ends = if marker == "+" || marker == "-"
        @change_ends ||= PhraseEnds.new(@phrase_source, true)
      else
        @phrase_ends ||= PhraseEnds.new(@phrase_source, false)
      end
      ends.has_end?(pattern, position - @phrase_source_start)
    end

    def red_parse_attr(regs, ref)
      txt = regs[ref.to_sym]
      new_regs = redcloth_attributes(txt)
      return regs.merge!(new_regs)
    end

    def red_parse_link_attr(regs, ref)
      txt = regs[ref.to_sym]
      new_regs = red_parse_title(redcloth_link_attributes(txt), ref)
      return regs.merge!(new_regs)
    end

    def red_parse_image_attr(regs, ref)
      return red_parse_title(regs, ref);
    end

    def red_parse_title(regs, ref)
      # Store title/alt
      name = regs[ref.to_sym]
      if ( !name.nil? )
        s = name.to_s
        p = s.length
        if (s[p - 1,1] == ')')
          level = -1
          p -= 1
          while (p > 0 && level < 0) do
            case s[p - 1, 1]
              when '('; level += 1
              when ')'; level -= 1
            end
            p -= 1
          end
          title = s[p + 1, (s.length - 1) - (p + 1)]
          p -= 1 if (p > 0 && s[p - 1, 1] == ' ')
          if (p != 0)
            regs[ref.to_sym] = s[0, p]
            regs[:title] = title
          end
        end
      end
      return regs;
    end

    def red_pass_code(regs, ref, meth)
      txt = regs[ref.to_sym]
      if (!txt.nil?)
        txt2 = ""
        rb_str_cat_escaped_for_preformatted(txt2, txt)
        regs[ref.to_sym] = txt2
      end
      return @textile_doc.send(meth, regs)
    end

    def redcloth_inline(textile_doc, data, refs, table_cell = false, depth = 0)
      @inline_depth = depth
      @table_cell = table_cell
      @textile_doc = textile_doc
      @data = data + "\0"
      @refs = refs
      @p = 0
      @pe = @data.length
      @orig_data = @data.dup
      CLEAR_REGS()
      @block = ""
    
      %% write init;
      %% write exec;
      ##%

      return block
    end
  
    def redcloth_attributes(str)
      return RedCloth::RedclothAttributes.redcloth_attributes(str)
    end
    def redcloth_link_attributes(str)
      return RedCloth::RedclothAttributes.redcloth_link_attributes(str)
    end
    
    def initialize
      %%{
        variable data  @data;
        variable p     @p;
        variable pe    @pe;
        variable cs    @cs;
        variable ts    @ts;
        variable te    @te;

        write data nofinal;
      }%%
    end
  end
end
