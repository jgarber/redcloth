# 
# redcloth_scan.rb.rl
# 
# Copyright (C) 2009 Jason Garber
# 


%%{

  machine redcloth_scan;
  include redcloth_common "redcloth_common.rb.rl";

  action extend { @extend = @regs[:type] }
  action has_pre_end { has_terminator?("</pre>") }
  action skip_pre_body { fexec(next_terminator("</pre>") + "</pre>".length); }
  action embedded_div_enabled { @textile_doc.send(:embedded_div_enabled?) }
  action check_block_extension {
    if @extend && !@textile_doc.send(:formatter_methods).include?(@extend.intern)
      @extend = nil
    end
  }
  action allow_raw_code { !@textile_doc.filter_html || code_end_in_pre? }

  include redcloth_scan "redcloth_scan.rl";

}%%

module RedCloth
  EXTENSION_LANGUAGE = "Ruby"
  
  class TextileDoc < String
    def to(formatter)
      self.delete!("\r")
      working_copy = self.clone
      working_copy.extend(formatter)
      
      if (working_copy.lite_mode)
        working_copy.send(:before_transform, self)
        return working_copy.redcloth_inline2(self, {})
      else
        return working_copy.redcloth_transform2(self)
      end
    end
    
    class ParseError < Exception; end
    
    def redcloth_transform2(textile_doc)
      before_transform(textile_doc)
      finish_transform(RedCloth::RedclothScan.transform(self, textile_doc, nil))
    end
    
    def redcloth_inline2(textile_doc, refs)
      return RedCloth::RedclothInline.redcloth_inline2(self, textile_doc, refs)
    end
    
    def html_esc(input, level=nil)
      return "" if input.nil? || input.empty?

      str = input.dup
      str.gsub!('&') { amp({}) }
      str.gsub!('>') { gt({}) }
      str.gsub!('<') { lt({}) }
      if (level != :html_escape_preformatted)
        str.gsub!("\n") { br({}) }
        str.gsub!('"') { quot({}) }
        str.gsub!("'") { level == :html_escape_attributes ? apos({}) : squot({}) }
      end
      return str;
    end
    
    LATEX_ESCAPE_CHARACTERS = {
      '{' => "#123",
      '}' => "#125",
      '\\' => "#92",
      '#' => "#35",
      '$' => "#36",
      '%' => "#37",
      '&' => "amp",
      '_' => "#95",
      '^' => "circ",
      '~' => "tilde",
      '<' => "lt",
      '>' => "gt",
      '\n'=> "#10"
    }    
    def latex_esc(str)
      return "" if str.nil? || str.empty?
      
      ch_regex = Regexp.new(LATEX_ESCAPE_CHARACTERS.keys.map {|ch| Regexp.escape(ch) }.join("|"))
      str.gsub(ch_regex) {|ch| entity({:text => LATEX_ESCAPE_CHARACTERS[ch]}) }
    end
  end

  class BaseScanner
    def has_terminator?(delimiter)
      !next_terminator(delimiter).nil?
    end

    def code_end_in_pre?
      code_end = next_terminator("</code>")
      return false unless code_end

      pre_end = next_terminator("</pre>")
      pre_end.nil? || code_end < pre_end
    end

    def next_terminator(delimiter, position = @p)
      if @segment_end.nil? || position > @segment_end
        @segment_start = @p
        @segment_end = @data.index("\0", @p) || @data.length
        @segment = @data[@segment_start...@segment_end]
        @terminators = {}
      end
      offset = position - @segment_start
      match, next_search = @terminators[delimiter]
      if next_search.nil? || offset >= next_search
        match = @segment.index(delimiter, offset)
        @terminators[delimiter] = [match, (match || @segment.length) + 1]
      end
      @segment_start + match if match && offset <= match
    end

    def SVG_BEGIN()
      @svg_start = @ts
      @svg_depth = 1
    end
    def SVG_OPEN()
      @svg_depth += 1
    end
    def SVG_CLOSE()
      @svg_depth -= 1
    end
    def SVG_STANDALONE(mode)
      @svg_standalone = mode
    end
    def SVG_END_AT_EOF()
      @te = @ts
    end
    def SVG_APPEND(output)
      output << STR_NEW(@svg_start, @te - @svg_start)
    end
    def SVG_RENDER(output)
      output << @textile_doc.inline_html(:text => STR_NEW(@svg_start, @te - @svg_start))
    end
    def RAW_PREFORMATTED(output)
      output << @textile_doc.raw_preformatted(:text => STR_NEW(@ts, @te - @ts))
    end

    attr_accessor :p, :pe, :refs
    attr_reader :data
    attr_accessor :orig_data, :cs, :act, :ts, :te, :reg, :bck, :eof,
      :html, :table, :block, :regs, :attr_regs
    attr_accessor :list_layout, :list_type, :list_index, :list_continue, :listm, 
      :refs_found, :plain_block

    def STR_NEW(p,n)
      @data[p, n]
    end
    def MARK()
      @reg = @p
    end
    def MARK_B()
      @bck = @p
    end
    def MARK_ATTR()
      @attr_reg = @p
    end
    def CLEAR_REGS()
      @regs = {}
      @attr_regs = {}
    end
    def RESET_REG()
      @reg = nil
    end
    def CAT(h)
      h << @data[@ts, @te - @ts]
    end
    def CLEAR(h)
      h.replace("")
    end
    def RSTRIP_BANG(h)
      h.rstrip!
    end
    def SET_PLAIN_BLOCK(t) 
      @plain_block = t
    end
    def RESET_TYPE()
      @regs[:type] = @plain_block
    end
    def INLINE(h, t)
      h << @textile_doc.send(t, @regs)
    end
    def DONE(h)
      @html << h
      CLEAR(h)
      CLEAR_REGS()
    end
    def PASS(h, a, t)
      h << red_pass(@regs, a.to_sym, t, @refs, @table_cell, @inline_depth + 1)
    end
    def PASS_CELL(output)
      output << red_pass(@regs, :text, "td", @refs, true, 0)
    end
    def PARSE_ATTR(a)
      red_parse_attr(@regs, a)
    end
    def PARSE_LINK_ATTR(a)
      red_parse_link_attr(@regs, a)
    end
    def PARSE_IMAGE_ATTR(a)
      red_parse_image_attr(@regs, a)
    end
    def PASS_CODE(h, a, t)
      h << red_pass_code(@regs, a, t)
    end
    def ADD_BLOCK()
      @html << red_block(@regs, @block, @refs)
      @extend = nil
      CLEAR(@block)
      CLEAR_REGS()
    end
    def ADD_LIST_ITEM()
      start = @attr_regs[:start]
      continuation = @attr_regs[:list_continue]
      ADD_BLOCK()
      @attr_regs[:start] = start unless start.nil?
      @attr_regs[:list_continue] = continuation unless continuation.nil?
    end
    def ADD_EXTENDED_BLOCK()
      @html << red_block(@regs, @block, @refs)
      CLEAR(@block)
    end
    def END_EXTENDED()
      @extend = nil
      CLEAR_REGS()
    end
    def ADD_BLOCKCODE()
      @html << red_blockcode(@regs, @block)
      CLEAR(@block)
      CLEAR_REGS()
    end
    def ADD_EXTENDED_BLOCKCODE()
      @html << red_blockcode(@regs, @block)
      CLEAR(@block)
    end
    def ASET(t, v)
      @regs[t.to_sym] = v
    end
    def ATTR_SET(t, v)
      @attr_regs[t.to_sym] = v
    end
    def ATTR_INC(t)
      red_inc(@attr_regs, t.to_sym)
    end
    def SET_ATTRIBUTES()
      SET_ATTRIBUTE("class_buf", "class")
      SET_ATTRIBUTE("id_buf", "id")
      SET_ATTRIBUTE("lang_buf", "lang")
      SET_ATTRIBUTE("style_buf", "style")
      @regs.merge!(@attr_regs)
    end
    def SET_ATTRIBUTE(b, a)
      @regs[a.to_sym] = @regs[b.to_sym] unless @regs[b.to_sym].nil?
    end
    def TRANSFORM(t, finish)
      if @reg && finish > @reg && @reg >= @ts
        str = self.class.transform(@textile_doc, STR_NEW(@reg, finish - @reg), @refs)
        @regs[t.to_sym] = str
      else
        @regs[t.to_sym] = nil
      end
    end
    def STORE(t)
      if (@reg && @p > @reg && @reg >= @ts)
        str = @data[@reg, @p - @reg]
        @regs[t.to_sym] = str
        # /*printf("STORE(" T ") '%s' (p:'%s' reg:'%s')\n", RSTRING_PTR(str), p, reg);*/  \
      else
        @regs[t.to_sym] = nil
      end
    end
    def STORE_B(t)
      if (@bck && @p > @bck && @bck >= @ts)
        str = @data[@bck, @p - @bck]
        @regs[t.to_sym] = str
        # /*printf("STORE_B(" T ") '%s' (p:'%s' reg:'%s')\n", RSTRING_PTR(str), p, reg);*/  \
      else
        @regs[t.to_sym] = nil
      end
    end
    def STORE_ATTR(t)
      if (@attr_reg && @p > @attr_reg && (@attr_reg >= (@ts || 0)))
        str = @data[@attr_reg, @p - @attr_reg]
        @attr_regs[t.to_sym] = str
        # /*printf("STORE_B(" T ") '%s' (p:'%s' reg:'%s')\n", RSTRING_PTR(str), p, reg);*/  \
      else
        @attr_regs[t.to_sym] = nil
      end
    end
    def STORE_URL(t)
      if (@reg && @p > @reg && @reg >= @ts)
        @p = trim_url(@reg, @p)
        @te = @p
      end
      STORE_URL_VALUE(t)
    end
    def STORE_URL_VALUE(t)
      STORE(t)
      if ( ! @refs.nil? && @refs.has_key?(@regs[t.to_sym]) )
        @regs[t.to_sym] = @refs[@regs[t.to_sym]]
      end
    end
    # Count parentheses only once, when the trailing punctuation reaches a ')'.
    def trim_url(start, finish)
      balance = nil
      while finish > start
        case @data[finish - 1, 1]
        when ')'
          if balance.nil?
            balance = 0
            (start...finish).each do |cursor|
              case @data[cursor, 1]
              when '(' then balance += 1
              when ')' then balance -= 1
              end
            end
          end
          break if balance == 0
          balance += 1
        when '('
          balance -= 1 unless balance.nil?
        when '!', '"', '#', '$', '%', ']', '[', '&', '\'',
             '*', '+', ',', '-', '.', ':', ';', '=',
             '?', '@', '\\', '^', '_', '`', '|', '~'
          # Trim trailing punctuation.
        else
          break
        end
        finish -= 1
      end
      finish
    end
    def STORE_LINK_ALIAS()
      @refs_found[@regs[:text]] = @regs[:href]
    end
    def CLEAR_LIST()
      @list_layout = []
    end
    def SET_LIST_TYPE(t)
      @list_type = t
    end
    def NEST()
      @nest += 1
    end
    def RESET_NEST()
      @nest = 0
    end
    def LIST_LAYOUT()
      aint = 0
      aval = @list_index[@nest-1]
      aint = aval.to_i unless aval.nil?
      if (@list_type == "ol" && @nest > 0)
        @list_index[@nest-1] = aint + 1
      end
      if (@nest > @list_layout.length)
        SET_ATTRIBUTES();
        listm = sprintf("%s_open", @list_type)
        if (@regs[:list_continue])
          @regs[:list_continue] = nil
          @regs[:start] = @list_index[@nest-1]
        else
          start = @regs[:start]
          if (start.nil?)
            @list_index[@nest-1] = 1
          else
            start_num = start.to_i
            @list_index[@nest-1] = start_num
          end
        end
        @regs[:nest] = @nest
        @html << @textile_doc.send(listm, @regs)
        @list_layout[@nest-1] = @list_type
        CLEAR_REGS()
        ASET("first", true)
      end
      LIST_CLOSE()
      LIST_ITEM_CLOSE() unless @nest == 0
      CLEAR_REGS()
      @regs[:nest] = @list_layout.length
      ASET("type", "li_open")
    end
    def LIST_ITEM_CLOSE()
      @html << @textile_doc.send("li_close", @regs) unless @regs[:first]
    end
    def LIST_CLOSE()
      while (@nest < @list_layout.length)
        @regs[:nest] = @list_layout.length
        end_list = @list_layout.pop
        if (!end_list.nil?)
          listm = sprintf("%s_close", end_list)
          LIST_ITEM_CLOSE()
          @html << @textile_doc.send(listm, @regs)
        end
      end
    end

    def red_pass(regs, ref, meth, refs, table_cell, depth)
      txt = regs[ref]
      unless txt.nil?
        regs[ref] = if depth >= 64
          @textile_doc.send(:escape, txt)
        else
          RedCloth::RedclothInline.redcloth_inline2(@textile_doc, txt, refs, table_cell, depth)
        end
      end
      return @textile_doc.send(meth, regs)
    end

    def red_inc(regs, ref)
      aint = 0
      aval = regs[ref]
      aint = aval.to_i if (!aval.nil?)
      regs[ref] = aint + 1
    end

    def red_block(regs, block, refs)
      sym_text = :text
      btype = @regs[:type]
      block = block.strip
      if (!block.nil? && !btype.nil?)
        method = btype.intern
        if (method == :notextile)
          @regs[sym_text] = block
        else
          @regs[sym_text] = RedCloth::RedclothInline.redcloth_inline2(@textile_doc, block, refs)
        end
        if (@textile_doc.send(:formatter_methods).include? method) #FIXME: This is a hack to get around private method.
          block = @textile_doc.send(method, @regs)
        else
          fallback = @regs[:fallback]
          if (!fallback.nil?)
            fallback << @regs[sym_text]
            CLEAR_REGS()
            @regs[sym_text] = fallback
          end
          block = @textile_doc.p(@regs);
        end
      elsif !block.empty? && @textile_doc.filter_html
        # Text directly after a table has no block type.
        @regs[sym_text] = block
        block = @textile_doc.inline_html(@regs)
      end
      return block
    end

    def red_blockcode(regs, block)
      btype = regs[:type]
      if (block.length > 0)
        regs[:text] = block
        block = @textile_doc.send(btype, regs)
      end
      return block
    end

    def rb_str_cat_escaped(str, ts, te)
      source_str = STR_NEW(ts, te-ts);
      escaped_str = @textile_doc.send(:escape, source_str) #FIXME: This is a hack to get around private method.
      str << escaped_str
    end

    def rb_str_cat_escaped_for_preformatted(str, text)
      escaped_str = @textile_doc.send(:escape_pre, text) #FIXME: This is a hack to get around private method.
      str << escaped_str
    end
  end
  
  class RedclothScan < BaseScanner
    def self.transform(textile_doc, data, refs)
      self.new.transform(textile_doc, data, refs)
    end
    
    def transform(textile_doc, data, refs)
      @textile_doc = textile_doc
      @data = data + "\0"
      @refs = refs
      @p = 0
      @pe = @data.length
      @orig_data = data.dup
      @html = ""
      @table = ""
      @block = ""
      CLEAR_REGS()
    
      @list_layout = nil
      @list_index = [];
      SET_PLAIN_BLOCK("p")
      @extend = nil
      @listm = []
      @refs_found = {}
      top = 0
      stack = []
    
      %% write init;
      %% write exec;

      ADD_BLOCK() if (block.length > 0)

      if ( refs.nil? && !refs_found.empty? )
        return transform(@textile_doc, orig_data, refs_found)
      else
        @textile_doc.send(:after_transform, html)
        return html
      end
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
