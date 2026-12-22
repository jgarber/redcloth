%%{
  
  machine redcloth_common;
  
  action esc { rb_str_cat_escaped(@block, @ts, @te); }
  action esc_pre { rb_str_cat_escaped_for_preformatted(@block, STR_NEW(@ts, @te-@ts)); }
  action has_notextile_end { has_terminator?("</notextile>") }
  action endnotes_enabled { @textile_doc.send(:endnotes_enabled?) }
  action endnotes_disabled { !@textile_doc.send(:endnotes_enabled?) }
  
  action svg_outermost { @svg_depth == 1 }
  action svg_standalone { @svg_standalone == 1 }
  action svg_embedded { @svg_standalone == 0 }

  # conditionals
  action starts_line {
    @p == 0 || @data[(@p-1), 1] == "\r" || @data[(@p-1), 1] == "\n" || @data[(@p-1), 1] == "\f"
  }
  action after_open_paren { @p > 0 && @data[@p - 1, 1] == "(" }
  action starts_phrase {
    @p == 0 || @data[(@p-1), 1] == "\r" || @data[(@p-1), 1] == "\n" || @data[(@p-1), 1] == "\f" || @data[(@p-1), 1] == " "
  }
  action extended { !@extend.nil? }
  action not_extended { @extend.nil? }
  action following_hash_is_ol_not_id { 
    @data[(@p+1), 1] == "#" ? (@data[(@p+2), 1] == "#" || @data[(@p+2), 1] == "*" || @data[(@p+2), 1] == " ") : true
  }
  
  
  include redcloth_common "redcloth_common.rl";
  
}%%;
