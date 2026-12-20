/*
 * redcloth_scan.c.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
#define redcloth_scan_c

#define RSTRING_NOT_MODIFIED
#include <ruby.h>
#include "redcloth.h"

VALUE mRedCloth, super_ParseError, super_RedCloth, super_HTML, super_LATEX;
VALUE SYM_escape_preformatted, SYM_escape_attributes;

%%{

  machine redcloth_scan;
  # Parse bytes independently of the compiler's default char signedness.
  alphtype unsigned char;
  getkey (unsigned char)*p;
  include redcloth_common "redcloth_common.c.rl";

  # In text blocks only a newline, '<' or NUL can start another token.
  # A nested definition can end at pe without a NUL sentinel.
  action cat_text {
    char *end = te;
    while (end < pe && *end != '\n' && *end != '<' && *end != 0) ++end;
    rb_str_cat(block, ts, end - ts);
    fexec end;
  }
  action extend { extend = rb_hash_aref(regs, ID2SYM(rb_intern("type"))); }
  action has_pre_end { redcloth_has_terminator(&pre_end, p, "</pre>") }
  action skip_pre_body { fexec((char *)pre_end.match + sizeof("</pre>") - 1); }
  action allow_raw_code {
    !RTEST(rb_funcall(self, rb_intern("filter_html"), 0)) ||
      (redcloth_has_terminator(&code_end, p, "</code>") &&
       (!redcloth_has_terminator(&pre_end, p, "</pre>") || code_end.match < pre_end.match))
  }

  include redcloth_scan "redcloth_scan.rl";

}%%

%% write data nofinal;

VALUE
redcloth_transform(VALUE self, char *p, char *pe, VALUE refs)
{
  char *orig_p = p, *orig_pe = pe;
  struct redcloth_terminator notextile_end = { NULL, NULL };
  struct redcloth_terminator code_end = { NULL, NULL };
  struct redcloth_terminator pre_end = { NULL, NULL };
  int cs, act, nest = 0;
  char *svg_start = NULL;
  int svg_depth = 0, svg_standalone = 0;
  int top = 0, stack[1]; // Nested SVGs use svg_depth and do not call another state.
  char *ts = NULL, *te = NULL, *reg = NULL, *bck = NULL, *attr_reg = NULL, *eof = NULL;
  VALUE html = STR_NEW2("");
  VALUE table = STR_NEW2("");
  VALUE block = STR_NEW2("");
  VALUE regs, attr_regs; CLEAR_REGS()
  
  
  VALUE list_layout = Qnil;
  const char *list_type = NULL;
  VALUE list_index = rb_ary_new();
  VALUE plain_block; SET_PLAIN_BLOCK("p");
  VALUE extend = Qnil;
  char listm[10] = "";
  VALUE refs_found = rb_hash_new();
  
  %% write init;

  %% write exec;

  if (RSTRING_LEN(block) > 0)
  {
    ADD_BLOCK();
  }

  if ( NIL_P(refs) && rb_funcall(refs_found, rb_intern("empty?"), 0) == Qfalse ) {
    return redcloth_transform(self, orig_p, orig_pe, refs_found);
  } else {
    rb_funcall(self, rb_intern("after_transform"), 1, html);
    return html;
  }
}

VALUE
redcloth_transform2(VALUE self, VALUE str)
{
  StringValue(str);
  rb_funcall(self, rb_intern("before_transform"), 1, str);
  VALUE html = redcloth_transform(self, RSTRING_PTR(str), RSTRING_PTR(str) + RSTRING_LEN(str) + 1, Qnil);
  return rb_funcall(self, rb_intern("finish_transform"), 1, html);
}

/*
 * Converts special characters into HTML entities.
 */
static VALUE
redcloth_html_esc(int argc, VALUE* argv, VALUE self) //(self, str, level)
{
  VALUE str, level;
  rb_scan_args(argc, argv, "11", &str, &level);
  if (NIL_P(str))
    return STR_NEW2("");

  StringValue(str);
  const char *start = RSTRING_PTR(str);
  const char *end = start + RSTRING_LEN(str);
  const char *run = start;
  int preformatted = level == SYM_escape_preformatted;
  VALUE output = Qnil;

  for (const char *cursor = start; cursor < end; cursor++) {
    ID entity;
    switch (*cursor) {
      case '&': entity = rb_intern("amp"); break;
      case '>': entity = rb_intern("gt"); break;
      case '<': entity = rb_intern("lt"); break;
      case '\n':
        if (preformatted) continue;
        entity = rb_intern("br");
        break;
      case '"':
        if (preformatted) continue;
        entity = rb_intern("quot");
        break;
      case '\'':
        if (preformatted) continue;
        entity = level == SYM_escape_attributes ? rb_intern("apos") : rb_intern("squot");
        break;
      default:
        continue;
    }

    if (NIL_P(output))
      output = STR_NEW(run, cursor - run);
    else if (cursor > run)
      rb_str_cat(output, run, cursor - run);
    rb_str_concat(output, rb_funcall(self, entity, 1, rb_hash_new()));
    run = cursor + 1;
  }

  /* Plain text needs only one allocation and copy. */
  if (NIL_P(output))
    output = STR_NEW(start, end - start);
  else if (end > run)
    rb_str_cat(output, run, end - run);
  RB_GC_GUARD(str);
  return output;
}

/*
 * Converts special characters into LaTeX entities.
 */
static VALUE
redcloth_latex_esc(VALUE self, VALUE str)
{  
  VALUE new_str = STR_NEW2("");
  
  if (str == Qnil)
    return new_str;
    
  StringValue(str);
  
  if (RSTRING_LEN(str) == 0)
    return new_str;
  
  char *ts = RSTRING_PTR(str), *te = RSTRING_PTR(str) + RSTRING_LEN(str);
  char *t = ts, *t2 = ts;
  const char *ch = NULL;
  if (te <= ts) return Qnil;

  while (t2 < te) {
    ch = NULL;
    
    switch (*t2) 
    { 
      case '{':  ch = "#123";   break;
      case '}':  ch = "#125";   break;
      case '\\': ch = "#92";    break;
      case '#':  ch = "#35";    break;
      case '$':  ch = "#36";    break;
      case '%':  ch = "#37";    break;
      case '&':  ch = "amp";    break;
      case '_':  ch = "#95";    break;
      case '^':  ch = "circ";   break;
      case '~':  ch = "tilde";  break;
      case '<':  ch = "lt";     break;
      case '>':  ch = "gt";     break;
      case '\n': ch = "#10";    break;
    }

    if (ch != NULL)
    {
      if (t2 > t)
        rb_str_cat(new_str, t, t2-t);
      VALUE opts = rb_hash_new();
      rb_hash_aset(opts, ID2SYM(rb_intern("text")), STR_NEW2(ch));
      rb_str_concat(new_str, rb_funcall(self, rb_intern("entity"), 1, opts));
      t = t2 + 1;
    }

    t2++;
  }
  if (t2 > t)
    rb_str_cat(new_str, t, t2-t);
  
  return new_str;
}

/*
 * Transforms a Textile document with +formatter+
 */
static VALUE
redcloth_to(VALUE self, VALUE formatter)
{
  rb_funcall(self, rb_intern("delete!"), 1, STR_NEW2("\r"));
  VALUE working_copy = rb_obj_clone(self);
  rb_extend_object(working_copy, formatter);
  
  if (rb_funcall(working_copy, rb_intern("lite_mode"), 0) == Qtrue) {
    rb_funcall(working_copy, rb_intern("before_transform"), 1, self);
    return redcloth_inline2(working_copy, self, rb_hash_new());
  } else {
    return redcloth_transform2(working_copy, self);
  }
}

void Init_redcloth_scan()
{
  mRedCloth = rb_define_module("RedCloth");
  rb_define_const( mRedCloth, "EXTENSION_LANGUAGE", rb_str_new2("C") );
  /* A Textile document that can be converted to other formats. See
   the README for Textile syntax. */
  super_RedCloth = rb_define_class_under(mRedCloth, "TextileDoc", rb_cString);
  rb_define_method(super_RedCloth, "to", redcloth_to, 1);
  super_ParseError = rb_define_class_under(super_RedCloth, "ParseError", rb_eException);
  /* Escaping */
  rb_define_method(super_RedCloth, "html_esc", redcloth_html_esc, -1);
  rb_define_method(super_RedCloth, "latex_esc", redcloth_latex_esc, 1);
  SYM_escape_preformatted   = ID2SYM(rb_intern("html_escape_preformatted"));
  SYM_escape_attributes     = ID2SYM(rb_intern("html_escape_attributes"));
}
