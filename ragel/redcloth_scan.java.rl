/*
 * redcloth_scan.java.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
import static org.jruby.api.Convert.castAsModule;
import static org.jruby.api.Convert.toInt;
import static org.jruby.api.Create.newHash;
import static org.jruby.api.Define.defineModule;

import java.nio.charset.StandardCharsets;

import org.jruby.Ruby;
import org.jruby.RubyArray;
import org.jruby.RubyClass;
import org.jruby.RubyHash;
import org.jruby.RubyModule;
import org.jruby.RubyString;
import org.jruby.RubySymbol;
import org.jruby.anno.JRubyMethod;
import org.jruby.runtime.ThreadContext;
import org.jruby.runtime.builtin.IRubyObject;
import org.jruby.runtime.load.BasicLibraryService;
import org.jruby.util.ByteList;

public class RedclothScanService implements BasicLibraryService {

  static final class Terminator {
    private final byte[] delimiter;
    private int match = -1;
    private int nextSearch;

    int afterMatch() {
      return match + delimiter.length;
    }
    boolean endsBefore(Terminator other) {
      return match < other.match;
    }

    Terminator(String delimiter) {
      this.delimiter = delimiter.getBytes(StandardCharsets.US_ASCII);
    }

    int position() {
      return match;
    }

    // Cache the next closer, including searches that reach a NUL sentinel.
    boolean hasMatch(byte[] data, int start, int end) {
      if (start >= nextSearch) {
        int cursor = start;
        match = -1;
        while (cursor < end && data[cursor] != 0) {
          int offset = 0;
          while (offset < delimiter.length && cursor + offset < end
                 && data[cursor + offset] == delimiter[offset]) {
            offset++;
          }
          if (offset == delimiter.length) {
            match = cursor;
            break;
          }
          cursor++;
        }
        nextSearch = cursor + 1;
      }
      return match >= start;
    }
  }

  static class Base {
    final IRubyObject self;
    final ThreadContext context;
    final Ruby runtime;
    final byte[] data;
    final int orig_p = 0;
    final int pe;
    final int eof = -1;
    final Terminator notextileEnd = new Terminator("</notextile>");

    int p, cs, act, nest;
    int svgStart, svgDepth, svgStandalone;
    int top;
    final int[] stack = new int[1];
    int ts = -1, te = -1, reg = -1, bck = -1, attr_reg = -1;
    RubyString html, table, block;
    boolean tableCell;
    int inlineDepth;
    RubyHash regs, attr_regs;
    RubyArray<?> listLayout, listIndex;
    String listType;
    RubyString plainBlock;
    IRubyObject extend;
    IRubyObject refs;
    RubyHash refsFound;

    Base(IRubyObject self, byte[] source, int start, int length) {
      this(self, source, start, length, true);
    }

    Base(IRubyObject self, byte[] source, int start, int length, boolean atEnd) {
      this.self = self;
      this.runtime = self.getRuntime();
      this.context = runtime.getCurrentContext();

      // The shared Ragel grammar uses a NUL byte as its EOF token.
      data = new byte[length + 1];
      System.arraycopy(source, start, data, 0, length);
      pe = atEnd ? data.length : length;
    }

    RubyString emptyString() {
      return RubyString.newEmptyString(runtime, ((RubyString) self).getEncoding());
    }

    RubyString sourceString(byte[] bytes, int start, int length) {
      return stringSlice(self, bytes, start, length);
    }

    RubyString sourceString(String value) {
      byte[] bytes = value.getBytes(StandardCharsets.US_ASCII);
      return sourceString(bytes, 0, bytes.length);
    }

    IRubyObject get(RubyHash hash, String key) {
      return hash.op_aref(context, runtime.newSymbol(key));
    }

    void put(RubyHash hash, String key, IRubyObject value) {
      hash.op_aset(context, runtime.newSymbol(key), value);
    }

    void SET_ATTRIBUTES() {
      SET_ATTRIBUTE("class_buf", "class");
      SET_ATTRIBUTE("id_buf", "id");
      SET_ATTRIBUTE("lang_buf", "lang");
      SET_ATTRIBUTE("style_buf", "style");
      regs.callMethod(context, "merge!", attr_regs);
      attr_regs = newHash(context);
    }

    void SET_ATTRIBUTE(String from, String to) {
      IRubyObject value = get(regs, from);
      if (!value.isNil()) put(regs, to, value);
    }

    void CLEAR_LIST() {
      listLayout = RubyArray.newArray(context);
    }

    void SET_LIST_TYPE(String type) {
      listType = type;
    }

    void NEST() {
      nest++;
    }

    void RESET_NEST() {
      nest = 0;
    }

    void LIST_LAYOUT() {
      if ("ol".equals(listType) && nest > 0) {
        IRubyObject current = listIndex.entry(nest - 1);
        IRubyObject step = runtime.newFixnum(1);
        IRubyObject next = current.isNil() ? step : current.callMethod(context, "+", step);
        listIndex.store(context, nest - 1, next);
      }
      if (nest > listLayout.getLength()) {
        SET_ATTRIBUTES();
        if (!get(regs, "list_continue").isNil()) {
          put(regs, "list_continue", context.nil);
          put(regs, "start", listIndex.entry(nest - 1));
        } else {
          IRubyObject start = get(regs, "start");
          listIndex.store(context, nest - 1, start.isNil() ? runtime.newFixnum(1) : start.callMethod(context, "to_i"));
        }
        put(regs, "nest", runtime.newFixnum(nest));
        INLINE(html, listType + "_open");
        listLayout.store(context, nest - 1, sourceString(listType));
        CLEAR_REGS();
        ASET("first", "true");
      }
      LIST_CLOSE();
      if (nest != 0) LIST_ITEM_CLOSE();
      CLEAR_REGS();
      put(regs, "nest", runtime.newFixnum(listLayout.getLength()));
      ASET("type", "li_open");
    }

    void LIST_ITEM_CLOSE() {
      if (get(regs, "first").isNil()) INLINE(html, "li_close");
    }

    void LIST_CLOSE() {
      while (nest < listLayout.getLength()) {
        put(regs, "nest", runtime.newFixnum(listLayout.getLength()));
        IRubyObject type = listLayout.pop(context);
        if (!type.isNil()) {
          LIST_ITEM_CLOSE();
          INLINE(html, type.asJavaString() + "_close");
        }
      }
    }

    void TRANSFORM(String key, int end) {
      IRubyObject value = end > reg && reg >= ts
          ? new Transformer(self, data, reg, end - reg, refs, false).transform()
          : context.nil;
      put(regs, key, value);
    }

    void PASS(RubyString output, String key, String formatter) {
      passInline(output, key, formatter, tableCell, inlineDepth + 1);
    }

    void PASS_CELL(RubyString output) {
      passInline(output, "text", "td", true, 0);
    }

    private void passInline(RubyString output, String key, String formatter, boolean inCell, int depth) {
      IRubyObject text = get(regs, key);
      if (!text.isNil()) {
        put(regs, key, depth >= 64 ? self.callMethod(context, "escape", text)
            : RedclothInline.inline(self, text, refs, inCell, depth));
      }
      INLINE(output, formatter);
    }

    void STORE_LINK_ALIAS() {
      refsFound.op_aset(context, get(regs, "text"), get(regs, "href"));
    }

    void STORE_URL(String key) {
      if (p > reg && reg >= ts) {
        p = trimUrl(reg, p);
        te = p;
      }

      STORE_URL_VALUE(key);
    }

    void STORE_URL_VALUE(String key) {
      STORE(key);
      if (!refs.isNil()) {
        RubyHash aliases = (RubyHash) refs;
        IRubyObject value = aliases.fastARef(get(regs, key));
        if (value != null) put(regs, key, value);
      }
    }

    // Count parentheses only once, when the trailing punctuation reaches a ')'.
    private int trimUrl(int start, int end) {
      int balance = 0;
      boolean countedParentheses = false;
      while (end > start) {
        switch (data[end - 1]) {
          case ')':
            if (!countedParentheses) {
              for (int cursor = start; cursor < end; cursor++) {
                if (data[cursor] == '(') balance++;
                if (data[cursor] == ')') balance--;
              }
              countedParentheses = true;
            }
            if (balance == 0) return end;
            balance++;
            break;
          case '(':
            if (countedParentheses) balance--;
            break;
          case '!': case '"': case '#': case '$': case '%': case ']': case '[': case '&': case '\'':
          case '*': case '+': case ',': case '-': case '.': case ':':
          case ';': case '=': case '?': case '@': case '\\': case '^': case '_':
          case '`': case '|': case '~':
            break;
          default:
            return end;
        }
        end--;
      }
      return end;
    }

    RubyString formatBlock() {
      IRubyObject type = get(regs, "type");
      RubyString text = block.callMethod(context, "strip").convertToString();
      if (type.isNil()) {
        // Text directly after a table has no block type.
        if (text.isEmpty() || !self.callMethod(context, "filter_html").isTrue()) return text;
        put(regs, "text", text);
        return self.callMethod(context, "inline_html", regs).convertToString();
      }

      RubySymbol formatter = type.convertToString().intern(context);
      IRubyObject formatted = formatter == runtime.newSymbol("notextile")
          ? text
          : RedclothInline.inline(self, text, refs);
      put(regs, "text", formatted);

      RubyArray<?> methods = (RubyArray<?>) self.callMethod(context, "formatter_methods");
      if (methods.includes(context, formatter)) {
        return self.callMethod(context, formatter.asJavaString(), regs).convertToString();
      }

      IRubyObject fallback = get(regs, "fallback");
      RubyHash options = regs;
      if (!fallback.isNil()) {
        text = fallback.convertToString().append(formatted);
        options = newHash(context);
        put(options, "text", text);
      }
      return self.callMethod(context, "p", options).convertToString();
    }

    IRubyObject formatBlockCode() {
      if (block.isEmpty()) return block;
      put(regs, "text", block);
      return self.callMethod(context, get(regs, "type").asJavaString(), regs);
    }

    void escapeInto(RubyString output, byte[] bytes, int start, int end, String formatter) {
      RubyString text = sourceString(bytes, start, end - start);
      output.concat(context, self.callMethod(context, formatter, text));
    }

    void CLEAR_REGS() {
      regs = newHash(context);
      attr_regs = newHash(context);
    }

    void RESET_REG() {
      reg = -1;
    }

    void MARK() {
      reg = p;
    }

    void MARK_B() {
      bck = p;
    }

    void MARK_ATTR() {
      attr_reg = p;
    }

    void CAT(RubyString output) {
      output.cat(data, ts, te - ts);
    }

    void SET_PLAIN_BLOCK(String type) {
      plainBlock = sourceString(type);
    }

    void RESET_TYPE() {
      put(regs, "type", plainBlock);
    }

    void INLINE(RubyString output, String formatter) {
      output.append(self.callMethod(context, formatter, regs));
    }

    void SVG_BEGIN() {
      svgStart = ts;
      svgDepth = 1;
    }

    void SVG_OPEN() {
      svgDepth++;
    }

    void SVG_CLOSE() {
      svgDepth--;
    }

    void SVG_STANDALONE(int mode) {
      svgStandalone = mode;
    }

    void SVG_END_AT_EOF() {
      te = ts;
    }

    void SVG_APPEND(RubyString output) {
      output.cat(data, svgStart, te - svgStart);
    }

    void SVG_RENDER(RubyString output) {
      RubyHash options = newHash(context);
      put(options, "text", sourceString(data, svgStart, te - svgStart));
      output.append(self.callMethod(context, "inline_html", options));
    }

    void RAW_PREFORMATTED(RubyString output) {
      RubyHash options = newHash(context);
      put(options, "text", sourceString(data, ts, te - ts));
      output.append(self.callMethod(context, "raw_preformatted", options));
    }

    void RSTRIP_BANG(RubyString output) {
      output.callMethod(context, "rstrip!");
    }

    void ADD_BLOCK() {
      ADD_EXTENDED_BLOCK();
      END_EXTENDED();
    }

    void ADD_LIST_ITEM() {
      IRubyObject start = get(attr_regs, "start");
      IRubyObject continuation = get(attr_regs, "list_continue");
      ADD_BLOCK();
      if (!start.isNil()) put(attr_regs, "start", start);
      if (!continuation.isNil()) put(attr_regs, "list_continue", continuation);
    }

    void ADD_EXTENDED_BLOCK() {
      html.append(formatBlock());
      block = emptyString();
    }

    void ADD_BLOCKCODE() {
      ADD_EXTENDED_BLOCKCODE();
      CLEAR_REGS();
    }

    void ADD_EXTENDED_BLOCKCODE() {
      html.append(formatBlockCode());
      block = emptyString();
    }

    void END_EXTENDED() {
      extend = context.nil;
      CLEAR_REGS();
    }

    void ATTR_INC(String key) {
      IRubyObject value = get(attr_regs, key);
      int count = value.isNil() ? 0 : toInt(context, value);
      put(attr_regs, key, runtime.newFixnum(count + 1));
    }

    void ASET(String key, String value) {
      put(regs, key, sourceString(value));
    }

    void ATTR_SET(String key, String value) {
      put(attr_regs, key, sourceString(value));
    }

    void STORE(String key) {
      store(regs, key, reg);
    }

    void STORE_B(String key) {
      store(regs, key, bck);
    }

    void STORE_ATTR(String key) {
      store(attr_regs, key, attr_reg);
    }

    private void store(RubyHash hash, String key, int start) {
      put(hash, key, p > start && start >= ts ? sourceString(data, start, p - start) : context.nil);
    }
  }

  static RubyString stringSlice(IRubyObject self, byte[] data, int start, int length) {
    return RubyString.newString(self.getRuntime(), data, start, length, ((RubyString) self).getEncoding());
  }

  private static class Transformer extends Base {
%%{

  machine redcloth_scan;
  alphtype char;
  getkey (data[p] & 0xff);
  include redcloth_common "redcloth_common.java.rl";

  action extend { extend = get(regs, "type"); }
  action has_pre_end { preEnd.hasMatch(data, p, pe) }
  action skip_pre_body { fexec(preEnd.afterMatch()); }
  action embedded_div_enabled { self.callMethod(context, "embedded_div_enabled?").isTrue() }
  action check_block_extension {
    if (!extend.isNil()) {
      RubyArray<?> methods = (RubyArray<?>) self.callMethod(context, "formatter_methods");
      if (!methods.includes(context, extend.convertToString().intern(context))) {
        extend = context.nil;
      }
    }
  }
  action allow_raw_code { !self.callMethod(context, "filter_html").isTrue() || codeEndInPre() }

  include redcloth_scan "redcloth_scan.rl";

}%%

%% write data nofinal;

    private final boolean atEnd;
    private final Terminator codeEnd = new Terminator("</code>");
    private final Terminator preEnd = new Terminator("</pre>");

    private boolean codeEndInPre() {
      return codeEnd.hasMatch(data, p, pe) &&
        (!preEnd.hasMatch(data, p, pe) || codeEnd.endsBefore(preEnd));
    }

    Transformer(IRubyObject self, byte[] data, int start, int length, IRubyObject refs, boolean atEnd) {
      super(self, data, start, length, atEnd);
      this.refs = refs;
      this.atEnd = atEnd;
      html = emptyString();
      table = emptyString();
      block = emptyString();
      CLEAR_REGS();
      listIndex = RubyArray.newArray(context);
      SET_PLAIN_BLOCK("p");
      extend = context.nil;
      refsFound = newHash(context);
    }

    void CLEAR(RubyString output) {
      if (output == block) block = emptyString();
      if (output == table) table = emptyString();
    }

    void DONE(RubyString output) {
      html.append(output);
      CLEAR(output);
      CLEAR_REGS();
    }

    IRubyObject transform() {
      %% write init;
      %% write exec;

      if (!block.isEmpty()) ADD_BLOCK();
      if (refs.isNil() && !refsFound.isEmpty()) {
        return new Transformer(self, data, orig_p, pe - (atEnd ? 1 : 0), refsFound, atEnd).transform();
      }

      self.callMethod(context, "after_transform", html);
      return html;
    }
  }

  @JRubyMethod
  public static IRubyObject to(ThreadContext context, IRubyObject self, IRubyObject formatter) {
    self.callMethod(context, "delete!", context.runtime.newString("\r"));
    IRubyObject workingCopy = ((RubyString) self).rbClone(context, context.nil);
    castAsModule(context, formatter).extend_object(context, workingCopy);

    boolean liteMode = workingCopy.callMethod(context, "lite_mode") == context.tru;
    workingCopy.callMethod(context, "before_transform", self);
    if (liteMode) {
      return RedclothInline.inline(workingCopy, self, newHash(context));
    }

    ByteList input = RubyString.stringValue(self).getByteList();
    IRubyObject output = new Transformer(workingCopy, input.getUnsafeBytes(),
        input.begin(), input.realSize(), context.nil, true).transform();
    return workingCopy.callMethod(context, "finish_transform", output);
  }

  @JRubyMethod(required = 1, optional = 1)
  public static IRubyObject html_esc(ThreadContext context, IRubyObject self, IRubyObject[] args) {
    IRubyObject level = args.length == 2 ? args[1] : context.nil;
    boolean preformatted = level == context.runtime.newSymbol("html_escape_preformatted");
    boolean attributes = level == context.runtime.newSymbol("html_escape_attributes");
    return escape(context, self, args[0], false, preformatted, attributes);
  }

  @JRubyMethod
  public static IRubyObject latex_esc(ThreadContext context, IRubyObject self, IRubyObject string) {
    return escape(context, self, string, true, false, false);
  }

  private static RubyString escape(ThreadContext context, IRubyObject self, IRubyObject string,
                                   boolean latex, boolean preformatted, boolean attributes) {
    Ruby runtime = context.runtime;
    RubyString output = RubyString.newEmptyString(runtime, ((RubyString) self).getEncoding());
    if (string.isNil()) return output;

    ByteList input = RubyString.stringValue(string).getByteList();
    byte[] bytes = input.getUnsafeBytes();
    int start = input.begin();
    int end = start + input.realSize();
    for (int i = start; i < end; i++) {
      String entity = latex ? latexEntity(bytes[i]) : htmlEntity(bytes[i], preformatted, attributes);
      if (entity == null) continue;
      output.cat(bytes, start, i - start);
      RubyHash options = newHash(context);
      if (latex) options.op_aset(context, runtime.newSymbol("text"), runtime.newString(entity));
      output.concat(context, self.callMethod(context, latex ? "entity" : entity, options));
      start = i + 1;
    }
    return output.cat(bytes, start, end - start);
  }

  private static String htmlEntity(byte value, boolean preformatted, boolean attributes) {
    switch (value) {
      case '&': return "amp";
      case '>': return "gt";
      case '<': return "lt";
      case '\n': return preformatted ? null : "br";
      case '"': return preformatted ? null : "quot";
      case '\'': return preformatted ? null : attributes ? "apos" : "squot";
      default: return null;
    }
  }

  private static String latexEntity(byte value) {
    switch (value) {
      case '{': return "#123";
      case '}': return "#125";
      case '\\': return "#92";
      case '#': return "#35";
      case '$': return "#36";
      case '%': return "#37";
      case '&': return "amp";
      case '_': return "#95";
      case '^': return "circ";
      case '~': return "tilde";
      case '<': return "lt";
      case '>': return "gt";
      case '\n': return "#10";
      default: return null;
    }
  }

  @Override
  public boolean basicLoad(Ruby runtime) {
    ThreadContext context = runtime.getCurrentContext();
    RubyModule redCloth = defineModule(context, "RedCloth");
    redCloth.defineConstant(context, "EXTENSION_LANGUAGE", runtime.newString("Java"));
    RubyClass stringClass = runtime.getString();
    RubyClass textileDoc = redCloth.defineClassUnder(context, "TextileDoc", stringClass, stringClass.getAllocator());
    textileDoc.defineMethods(context, RedclothScanService.class);
    RubyClass exceptionClass = runtime.getException();
    textileDoc.defineClassUnder(context, "ParseError", exceptionClass, exceptionClass.getAllocator());
    return true;
  }
}
