/*
 * redcloth_inline.java.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
import org.jruby.RubyHash;
import org.jruby.RubyString;
import org.jruby.runtime.builtin.IRubyObject;
import org.jruby.util.ByteList;

public class RedclothInline extends RedclothScanService.Base {

%%{

  machine redcloth_inline;
  alphtype char;
  getkey (data[p] & 0xff);
  include redcloth_common "redcloth_common.java.rl";
  action has_ignore_end { hasIgnoreEnd(p) }
  action has_comment_end { commentEnd.hasMatch(data, p, pe) }
  action has_script_end { scriptEnd.hasMatch(data, p, pe) }
  action has_bracketed_code_end { bracketedCodeEnd.hasMatch(data, p, pe) }
  action has_cell_pre_end { tableCell && preEnd.hasMatch(data, p, pe) }
  action allow_raw_code { !self.callMethod(context, "filter_html").isTrue() || codeEnd.hasMatch(data, p, pe) }
  action allow_raw_code_in_pre {
    !self.callMethod(context, "filter_html").isTrue() ||
      (codeEnd.hasMatch(data, p, pe) && preEnd.hasMatch(data, p, pe) && codeEnd.endsBefore(preEnd))
  }
  include redcloth_inline "redcloth_inline.rl";

}%%

%% write data nofinal;

  private final RedclothScanService.Terminator ignoreEnd = new RedclothScanService.Terminator("==");
  private final RedclothScanService.Terminator commentEnd = new RedclothScanService.Terminator("-->");
  private final RedclothScanService.Terminator scriptEnd = new RedclothScanService.Terminator("</script>");
  private final RedclothScanService.Terminator bracketedCodeEnd = new RedclothScanService.Terminator("@]");
  private final RedclothScanService.Terminator preEnd = new RedclothScanService.Terminator("</pre>");
  private final RedclothScanService.Terminator codeEnd = new RedclothScanService.Terminator("</code>");

  private static boolean isSpace(byte value) {
    return value == ' ' || (value >= 9 && value <= 13);
  }

  private boolean hasIgnoreEnd(int start) {
    return start + 2 < pe && data[start + 1] != 0 && !isSpace(data[start + 1])
      && ignoreEnd.hasMatch(data, start + 2, pe) && !isSpace(data[ignoreEnd.position() - 1]);
  }

  private RedclothInline(IRubyObject self, ByteList input, IRubyObject refs, boolean tableCell) {
    super(self, input.getUnsafeBytes(), input.begin(), input.realSize());
    this.refs = refs;
    this.tableCell = tableCell;
    block = emptyString();
    extend = context.nil;
  }

  private RubyString scan() {
    %% write init;
    %% write exec;

    return block;
  }

  static RubyString inline(IRubyObject self, IRubyObject string, IRubyObject refs) {
    return inline(self, string, refs, false);
  }

  static RubyString inline(IRubyObject self, IRubyObject string, IRubyObject refs, boolean tableCell) {
    ByteList input = RubyString.stringValue(string).getByteList();
    return new RedclothInline(self, input, refs, tableCell).scan();
  }

  void PASS_CODE(RubyString output, String key, String formatter) {
    IRubyObject text = get(regs, key);
    if (!text.isNil()) {
      ByteList input = text.convertToString().getByteList();
      RubyString escaped = emptyString();
      escapeInto(escaped, input.getUnsafeBytes(), input.begin(), input.begin() + input.realSize(), "escape_pre");
      put(regs, key, escaped);
    }
    INLINE(output, formatter);
  }

  void PARSE_ATTR(String key) {
    RubyHash attrs = RedclothAttributes.attributes(self, get(regs, key));
    regs.callMethod(context, "merge!", attrs);
  }

  void PARSE_LINK_ATTR(String key) {
    RubyHash attrs = RedclothAttributes.linkAttributes(self, get(regs, key));
    parseTitle(attrs, key);
    regs.callMethod(context, "merge!", attrs);
  }

  void PARSE_IMAGE_ATTR(String key) {
    parseTitle(regs, key);
  }

  private void parseTitle(RubyHash attrs, String key) {
    IRubyObject text = get(attrs, key);
    if (text.isNil()) return;

    ByteList input = text.convertToString().getByteList();
    byte[] bytes = input.getUnsafeBytes();
    int start = input.begin();
    int end = start + input.realSize();
    if (end == start || bytes[end - 1] != ')') return;

    int split = end - 1;
    int level = -1;
    while (split > start && level < 0) {
      split--;
      if (bytes[split] == '(') level++;
      if (bytes[split] == ')') level--;
    }
    int titleStart = split + 1;
    if (split > start && bytes[split - 1] == ' ') split--;
    if (split > start) {
      put(attrs, key, sourceString(bytes, start, split - start));
      put(attrs, "title", sourceString(bytes, titleStart, end - 1 - titleStart));
    }
  }
}
