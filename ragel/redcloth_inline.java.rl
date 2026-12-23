/*
 * redcloth_inline.java.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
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
  action has_phrase_end { hasPhraseEnd(p, false) }
  action has_bracketed_phrase_end { hasPhraseEnd(p, true) }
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
  private static final String PHRASE_MARKERS = "@*+'?^~%-";
  private static final String PHRASE_BOUNDARIES = " !\"#$%&',-./:;=?\\^`|~[]()<\n";
  private static final byte[] RAW_LITERAL_OPEN = "<notextile>".getBytes(StandardCharsets.US_ASCII);
  private PhraseEnds phraseEnds;
  private PhraseEnds changeEnds;
  private int phraseSourceEnd = -1;

  private static boolean isSpace(byte value) {
    return value == ' ' || (value >= 9 && value <= 13);
  }

  private boolean isPhraseBreak(int cursor, int start, int end) {
    byte current = data[cursor];
    return current == 0x0b || current == '\f' || current == '\r' ||
      (current == '\n' && cursor + 1 < end && data[cursor + 1] == '\n' &&
       (cursor == start || !isSpace(data[cursor - 1])) &&
       (cursor + 2 == end || !isSpace(data[cursor + 2])));
  }

  private boolean hasPhraseEnd(int position, boolean bracketed) {
    byte marker = data[position];
    int slot = PHRASE_MARKERS.indexOf(marker);
    if (slot < 0 || pe - position < 3) return false;

    if (position >= phraseSourceEnd) {
      phraseSourceEnd = position;
      while (phraseSourceEnd < pe && data[phraseSourceEnd] != 0) phraseSourceEnd++;
    }

    PhraseEnds ends;
    if (marker == '+' || marker == '-') {
      if (changeEnds == null) changeEnds = new PhraseEnds(true);
      ends = changeEnds;
    } else {
      if (phraseEnds == null) phraseEnds = new PhraseEnds(false);
      ends = phraseEnds;
    }
    return ends.hasEnd(slot, position, bracketed);
  }

  private final class PhraseEnds {
    private final int[] last = new int[2 * PHRASE_MARKERS.length()];
    private RedclothScanService.Terminator literalEnd;
    private RedclothScanService.Terminator inlineLiteral;
    private int start;
    private int end = -1;

    PhraseEnds(boolean change) {
      literalEnd = change ? new RedclothScanService.Terminator("</notextile>") : null;
      inlineLiteral = change ? new RedclothScanService.Terminator("==") : null;
    }

    private int afterInlineLiteral(int opener) {
      int body = opener + 2;
      if (opener + 5 > phraseSourceEnd || data[opener + 1] != '=' || isSpace(data[body]) ||
          !inlineLiteral.hasMatch(data, body + 1, phraseSourceEnd) ||
          isSpace(data[inlineLiteral.position() - 1])) return -1;
      for (int cursor = body; cursor < inlineLiteral.position(); cursor++) {
        if (isPhraseBreak(cursor, body, phraseSourceEnd)) return -1;
      }
      return inlineLiteral.afterMatch();
    }

    private int indexEnds(int position) {
      boolean inStyleUrl = false;
      for (int cursor = position + 1; cursor < phraseSourceEnd; cursor++) {
        if (isPhraseBreak(cursor, position, phraseSourceEnd)) return cursor;
        byte current = data[cursor];
        int body = cursor + RAW_LITERAL_OPEN.length;
        if (literalEnd != null && current == '<' && body <= phraseSourceEnd &&
            Arrays.equals(data, cursor, body, RAW_LITERAL_OPEN, 0, RAW_LITERAL_OPEN.length) &&
            literalEnd.hasMatch(data, body, phraseSourceEnd)) {
          cursor = literalEnd.afterMatch() - 1;
          continue;
        }
        if (inlineLiteral != null && (isSpace(current) || current == ')')) inStyleUrl = false;
        if (inlineLiteral != null && current == '(' && cursor - position >= 3 &&
            Character.toLowerCase(data[cursor - 3]) == 'u' &&
            Character.toLowerCase(data[cursor - 2]) == 'r' &&
            Character.toLowerCase(data[cursor - 1]) == 'l') inStyleUrl = true;
        if (inlineLiteral != null && !inStyleUrl && current == '=') {
          int after = afterInlineLiteral(cursor);
          if (after >= 0) {
            cursor = after - 1;
            continue;
          }
        }
        if (isSpace(data[cursor - 1])) continue;
        int slot = PHRASE_MARKERS.indexOf(current);
        if (slot < 0) continue;
        int after = cursor + 1;
        if ("^~%-".indexOf(current) >= 0) {
          if (after < phraseSourceEnd && data[after] == ']') last[slot + PHRASE_MARKERS.length()] = cursor;
          if (after != phraseSourceEnd && PHRASE_BOUNDARIES.indexOf(data[after]) < 0) continue;
        }
        if (current == '?' && (after == phraseSourceEnd || data[after] != '?')) continue;
        last[slot] = cursor;
      }
      return phraseSourceEnd;
    }

    boolean hasEnd(int slot, int position, boolean bracketed) {
      if (position < start || position >= end) {
        if (position < start && literalEnd != null) {
          literalEnd = new RedclothScanService.Terminator("</notextile>");
          inlineLiteral = new RedclothScanService.Terminator("==");
        }
        start = position;
        Arrays.fill(last, -1);
        end = indexEnds(position);
      }
      if (bracketed) slot += PHRASE_MARKERS.length();
      return last[slot] > position + 1;
    }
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
