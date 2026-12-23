/*
 * redcloth_inline.c.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
#define RSTRING_NOT_MODIFIED
#include <ctype.h>
#include <limits.h>
#include <ruby.h>
#include "redcloth.h"

enum { PHRASE_MARKER_SLOTS = 11 };
static const unsigned char phrase_slots[UCHAR_MAX + 1] = {
  ['@'] = 1, ['*'] = 2, ['+'] = 3, ['\''] = 4, ['?'] = 5,
  ['^'] = 6, ['~'] = 7, ['%'] = 8, ['-'] = 9, ['('] = 10
};

struct redcloth_phrase_ends {
  const char *start;
  const char *end;
  const char *source_end;
  const char *no_literal_end_from;
  const char *last[2][PHRASE_MARKER_SLOTS];
};

static int
phrase_space(char byte)
{
  return byte == ' ' || (byte >= '\t' && byte <= '\r');
}

/* mspace permits spaces, tabs, and line feeds, except a run of exactly
 * two line feeds. */
static int
phrase_break(const char *cursor, const char *start, const char *end)
{
  return *cursor == '\v' || *cursor == '\f' || *cursor == '\r' ||
    (*cursor == '\n' && end - cursor >= 2 && cursor[1] == '\n' &&
     (cursor == start || !phrase_space(cursor[-1])) &&
     (cursor + 2 == end || !phrase_space(cursor[2])));
}

static const char *
inline_literal_end(const char *start, const char *end)
{
  if (end - start < 5 || start[1] != '=' || phrase_space(start[2])) return NULL;
  const char *body = start + 2;
  const char *close = strstr(body + 1, "==");
  if (!close || phrase_space(close[-1])) return NULL;
  for (const char *cursor = body; cursor < close; ++cursor) {
    if (phrase_break(cursor, body, end)) return NULL;
  }
  return close + 2;
}

static const char *
index_phrase_ends(struct redcloth_phrase_ends *ends, const char *start, int change)
{
  const char *end = ends->source_end;
  int in_style_url = 0;
  for (const char *cursor = start + 1; cursor < end; ++cursor) {
    if (phrase_break(cursor, start, end)) return cursor;
    if (change && *cursor == '<' && !strncmp(cursor, "<notextile>", 11) &&
        (!ends->no_literal_end_from || cursor + 11 < ends->no_literal_end_from)) {
      const char *close = strstr(cursor + 11, "</notextile>");
      if (close) {
        cursor = close + 11;
        continue;
      }
      ends->no_literal_end_from = cursor + 11;
    }
    /* In the optional change attributes, '=' can occur inside style_url. */
    if (change && (phrase_space(*cursor) || *cursor == ')')) in_style_url = 0;
    if (change && *cursor == '(' && cursor - start >= 3 &&
        (cursor[-3] == 'u' || cursor[-3] == 'U') &&
        (cursor[-2] == 'r' || cursor[-2] == 'R') &&
        (cursor[-1] == 'l' || cursor[-1] == 'L')) in_style_url = 1;
    if (change && !in_style_url && *cursor == '=') {
      const char *after = inline_literal_end(cursor, end);
      if (after) {
        cursor = after - 1;
        continue;
      }
    }
    if (*cursor == '(') continue;
    unsigned char slot = *cursor == ')' && cursor + 1 < end && cursor[1] == '!'
      ? phrase_slots['('] : phrase_slots[(unsigned char)*cursor];
    if (!slot || phrase_space(cursor[-1])) continue;
    if (strchr("^~%-", *cursor)) {
      if (cursor + 1 < end && cursor[1] == ']') ends->last[1][slot] = cursor;
      /* Same following characters as end_markup_phrase in the grammar. */
      if (cursor + 1 != end && !strchr(" !\"#$%&',-./:;=?\\^`|~[]()<\n", cursor[1])) continue;
    }
    if (*cursor == '?' && (cursor + 1 == end || cursor[1] != '?')) continue;
    ends->last[0][slot] = cursor;
  }
  return end;
}

/* A closer needs a non-whitespace byte before it since phrase bodies end
 * with chars. Check only the suffix; Ragel still matches the full phrase.
 * Cache the last candidate (including a miss) for each kind of opener. */
static int
redcloth_has_phrase_end(struct redcloth_phrase_ends *ends, const char *p,
                         const char *pe, int bracketed)
{
  unsigned char slot = phrase_slots[(unsigned char)*p];
  if (!slot || pe - p < 3 || !p[1] || phrase_space(p[1])) return 0;

  if (!ends->source_end || p >= ends->source_end) {
    const char *nul = memchr(p, '\0', pe - p);
    ends->source_end = nul ? nul : pe;
    ends->no_literal_end_from = NULL;
  }
  if (!ends->end || p < ends->start || p >= ends->end) {
    ends->start = p;
    memset(ends->last, 0, sizeof(ends->last));
    ends->end = index_phrase_ends(ends, p, *p == '+' || *p == '-');
  }

  const char *last = ends->last[bracketed][slot];
  return last && last > p + 1;
}

/* Ragel may retry the same run from each punctuation mark. Remember
 * the last possible relative image path and the end of a decimal run. */
struct image_path {
  const char *start, *end, *last;
};

static int
has_image_path(struct image_path *path, struct redcloth_phrase_ends *ends, const char *p, const char *pe)
{
  if (!path->end || p < path->start || p >= path->end) {
    path->start = p;
    path->last = NULL;
    const char *safe = NULL;
    const char *cursor = p;
    while ((unsigned char)*cursor > ' ' && *cursor != 127 && !strchr("<>\"", *cursor)) {
      if (*cursor == '%') {
        if (!isxdigit((unsigned char)cursor[1]) || !isxdigit((unsigned char)cursor[2])) break;
        cursor += 3;
        continue;
      }
      if (strchr("/;?", *cursor) && !safe) break;
      if (*cursor == '!' || (*cursor == '(' && safe && redcloth_has_phrase_end(ends, cursor, pe, 0)))
        path->last = safe;
      if (isalnum((unsigned char)*cursor) || strchr("$-_.", *cursor)) safe = cursor;
      ++cursor;
    }
    path->end = cursor;
  }
  return path->last && p <= path->last;
}

static int
has_dimension(const char **end, const char *p)
{
  if (!*end || p >= *end) *end = p + strspn(p, "0123456789.");
  const char *after = *end;
  if (*after == '\'' || *after == '"') ++after;
  if (*after == 'x') ++after;
  else if (!strncmp(after, " x ", 3)) after += 3;
  else return 0;
  return isdigit((unsigned char)*after) || *after == '.';
}

%%{

  machine redcloth_inline;
  # Parse bytes independently of the compiler's default char signedness.
  alphtype unsigned char;
  getkey (unsigned char)*p;
  include redcloth_common "redcloth_common.c.rl";
  action has_ignore_end {
    p[1] && !isspace((unsigned char)p[1]) &&
      redcloth_has_terminator(&ignore_end, p + 2, "==") &&
      !isspace((unsigned char)ignore_end.match[-1])
  }
  action has_acronym_end { redcloth_has_terminator(&acronym_end, p, ")") }
  action has_dimension { has_dimension(&dimension_end, p) }
  action has_image_path {
    (p > orig_p && strchr(")]}", p[-1])) || has_image_path(&image_path, &phrase_ends, p, pe)
  }
  action has_comment_end { redcloth_has_terminator(&comment_end, p, "-->") }
  action has_script_end { redcloth_has_terminator(&script_end, p, "</script>") }
  action has_bracketed_code_end { redcloth_has_terminator(&bracketed_code_end, p, "@]") }
  action has_phrase_end { redcloth_has_phrase_end((*p == '+' || *p == '-') ? &change_ends : &phrase_ends, p, pe, 0) }
  action has_bracketed_phrase_end { redcloth_has_phrase_end(*p == '-' ? &change_ends : &phrase_ends, p, pe, 1) }
  action has_cell_pre_end { table_cell && redcloth_has_terminator(&pre_end, p, "</pre>") }
  action allow_raw_code {
    !RTEST(rb_funcall(self, rb_intern("filter_html"), 0)) || redcloth_has_terminator(&code_end, p, "</code>")
  }
  action allow_raw_code_in_pre {
    !RTEST(rb_funcall(self, rb_intern("filter_html"), 0)) ||
      (redcloth_has_terminator(&code_end, p, "</code>") &&
       redcloth_has_terminator(&pre_end, p, "</pre>") && code_end.match < pre_end.match)
  }
  include redcloth_inline "redcloth_inline.rl";

}%%

%% write data nofinal;

static VALUE redcloth_inline(VALUE self, char *p, char *pe, VALUE refs, int table_cell, int depth);

VALUE
red_pass(VALUE self, VALUE regs, VALUE ref, ID meth, VALUE refs, int table_cell, int depth)
{
  VALUE txt = rb_hash_aref(regs, ref);
  if (!NIL_P(txt)) {
    StringValue(txt);
    char *start = RSTRING_PTR(txt);
    VALUE content = depth >= 64
      ? rb_funcall(self, rb_intern("escape"), 1, txt)
      : redcloth_inline(self, start, start + RSTRING_LEN(txt) + 1, refs, table_cell, depth);
    rb_hash_aset(regs, ref, content);
  }
  return rb_funcall(self, meth, 1, regs);
}

VALUE
red_parse_attr(VALUE self, VALUE regs, VALUE ref)
{
  VALUE txt = rb_hash_aref(regs, ref);
  VALUE new_regs = redcloth_attributes(self, txt);
  return rb_funcall(regs, rb_intern("merge!"), 1, new_regs);
}

VALUE
red_parse_link_attr(VALUE self, VALUE regs, VALUE ref)
{
  VALUE txt = rb_hash_aref(regs, ref);
  VALUE new_regs = red_parse_title(self, redcloth_link_attributes(self, txt), ref);
  
  return rb_funcall(regs, rb_intern("merge!"), 1, new_regs);
}

VALUE
red_parse_image_attr(VALUE self, VALUE regs, VALUE ref)
{
  
  return red_parse_title(self, regs, ref);
}

VALUE
red_parse_title(VALUE self, VALUE regs, VALUE ref)
{
  // Store title/alt
  VALUE txt = rb_hash_aref(regs, ref);
  if ( txt != Qnil ) {
    char *p = RSTRING_PTR(txt) + RSTRING_LEN(txt);
    if (*(p - 1) == ')') {
      signed char level = -1;
      p--;
      while (p > RSTRING_PTR(txt) && level < 0) {
        switch(*(p - 1)) {
          case '(': ++level; break;
          case ')': --level; break;
        }
        --p;
      }
      VALUE title = STR_NEW(p + 1, RSTRING_PTR(txt) + RSTRING_LEN(txt) - 2 - p );
      if (p > RSTRING_PTR(txt) && *(p - 1) == ' ') --p;
      if (p != RSTRING_PTR(txt)) {
        rb_hash_aset(regs, ref, STR_NEW(RSTRING_PTR(txt), p - RSTRING_PTR(txt) ));
        rb_hash_aset(regs, ID2SYM(rb_intern("title")), title);
      }
    }
  }
  return regs;
}

VALUE
red_pass_code(VALUE self, VALUE regs, VALUE ref, ID meth)
{
  VALUE txt = rb_hash_aref(regs, ref);
  if (!NIL_P(txt)) {
    VALUE txt2 = STR_NEW2("");
    rb_str_cat_escaped_for_preformatted(self, txt2, RSTRING_PTR(txt), RSTRING_PTR(txt) + RSTRING_LEN(txt));
    rb_hash_aset(regs, ref, txt2);
  }
  return rb_funcall(self, meth, 1, regs);
}

VALUE
red_block(VALUE self, VALUE regs, VALUE block, VALUE refs)
{
  ID method;
  VALUE fallback;
  VALUE sym_text = ID2SYM(rb_intern("text"));
  VALUE btype = rb_hash_aref(regs, ID2SYM(rb_intern("type")));
  block = rb_funcall(block, rb_intern("strip"), 0);
  VALUE attr_regs = rb_hash_new();
  if ((!NIL_P(block)) && !NIL_P(btype))
  {
    method = rb_str_intern(btype);
    if (method == ID2SYM(rb_intern("notextile"))) {
      rb_hash_aset(regs, sym_text, block);
    } else {
      rb_hash_aset(regs, sym_text, redcloth_inline2(self, block, refs));
    }
    if (rb_ary_includes(rb_funcall(self, rb_intern("formatter_methods"), 0), method)) {
      block = rb_funcall(self, SYM2ID(method), 1, regs);
    } else {
      fallback = rb_hash_aref(regs, ID2SYM(rb_intern("fallback")));
      if (!NIL_P(fallback)) {
        rb_str_append(fallback, rb_hash_aref(regs, sym_text));
        CLEAR_REGS();
        rb_hash_aset(regs, sym_text, fallback);
      }
      block = rb_funcall(self, rb_intern("p"), 1, regs);
    }
  }
  else if (RSTRING_LEN(block) > 0 && RTEST(rb_funcall(self, rb_intern("filter_html"), 0)))
  {
    /* Text directly after a table has no block type. */
    rb_hash_aset(regs, sym_text, block);
    block = rb_funcall(self, rb_intern("inline_html"), 1, regs);
  }
  return block;
}

VALUE
red_blockcode(VALUE self, VALUE regs, VALUE block)
{
  VALUE btype = rb_hash_aref(regs, ID2SYM(rb_intern("type")));
  if (RSTRING_LEN(block) > 0)
  {
    rb_hash_aset(regs, ID2SYM(rb_intern("text")), block);
    block = rb_funcall(self, rb_intern(RSTRING_PTR(btype)), 1, regs);
  }
  return block;
}

void
red_inc(VALUE regs, VALUE ref)
{
  int aint = 0;
  VALUE aval = rb_hash_aref(regs, ref);
  if (aval != Qnil) aint = NUM2INT(aval);
  rb_hash_aset(regs, ref, INT2NUM(aint + 1));
}

static VALUE
redcloth_inline(VALUE self, char *p, char *pe, VALUE refs, int table_cell, int depth)
{
  int cs, act;
  char *ts = NULL, *te = NULL, *reg = NULL, *bck = NULL, *attr_reg = NULL, *eof = NULL;
  char *orig_p = p;
  char *svg_start = NULL;
  int svg_depth = 0;
  struct redcloth_terminator ignore_end = { NULL, NULL };
  struct redcloth_terminator acronym_end = { NULL, NULL };
  struct image_path image_path = { 0 };
  const char *dimension_end = NULL;
  struct redcloth_terminator comment_end = { NULL, NULL };
  struct redcloth_terminator script_end = { NULL, NULL };
  struct redcloth_terminator bracketed_code_end = { NULL, NULL };
  struct redcloth_phrase_ends phrase_ends = { 0 };
  struct redcloth_phrase_ends change_ends = { 0 };
  struct redcloth_terminator pre_end = { NULL, NULL };
  struct redcloth_terminator code_end = { NULL, NULL };
  struct redcloth_terminator notextile_end = { NULL, NULL };
  VALUE block = STR_NEW2("");
  VALUE regs = Qnil;
  VALUE attr_regs = Qnil;
  
  %% write init;

  %% write exec;

  return block;
}

/** Append characters to a string, escaping (&, <, >, ", ') using the formatter's escape method.
  * @param str ruby string
  * @param ts  start of character buffer to append
  * @param te  end of character buffer
  */
void
rb_str_cat_escaped(VALUE self, VALUE str, char *ts, char *te)
{
  VALUE source_str = STR_NEW(ts, te-ts);
  VALUE escaped_str = rb_funcall(self, rb_intern("escape"), 1, source_str);
  rb_str_concat(str, escaped_str);
}

void
rb_str_cat_escaped_for_preformatted(VALUE self, VALUE str, char *ts, char *te)
{
  VALUE source_str = STR_NEW(ts, te-ts);
  VALUE escaped_str = rb_funcall(self, rb_intern("escape_pre"), 1, source_str);
  rb_str_concat(str, escaped_str);
}

VALUE
redcloth_inline2(VALUE self, VALUE str, VALUE refs)
{
  StringValue(str);
  return redcloth_inline(self, RSTRING_PTR(str), RSTRING_PTR(str) + RSTRING_LEN(str) + 1, refs, 0, 0);
}
