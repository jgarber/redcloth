%%{
  
  machine redcloth_common;
  
  action esc { rb_str_cat_escaped(self, block, ts, te); }
  action esc_pre { rb_str_cat_escaped_for_preformatted(self, block, ts, te); }
  action has_notextile_end { redcloth_has_terminator(&notextile_end, p, "</notextile>") }
  action endnotes_enabled { RTEST(rb_funcall(self, rb_intern("endnotes_enabled?"), 0)) }
  action endnotes_disabled { !RTEST(rb_funcall(self, rb_intern("endnotes_enabled?"), 0)) }
  
  action svg_outermost { svg_depth == 1 }
  action svg_standalone { svg_standalone == 1 }
  action svg_embedded { svg_standalone == 0 }

  # conditionals
  action starts_line {
    p == orig_p || *(p-1) == '\r' || *(p-1) == '\n' || *(p-1) == '\f'
  }
  action after_open_paren { p > orig_p && p[-1] == '(' }
  action starts_phrase {
    p == orig_p || *(p-1) == '\r' || *(p-1) == '\n' || *(p-1) == '\f' || *(p-1) == ' '
  }
  action extended { !NIL_P(extend) }
  action not_extended { NIL_P(extend) }
  action following_hash_is_ol_not_id { 
    (*(p+1) == '#') ? (*(p+2) == '#' || *(p+2) == '*' || *(p+2) == ' ') : 1 == 1
  }


  include redcloth_common "redcloth_common.rl";
  
}%%;
