%%{

  machine redcloth_common;

  action esc { escapeInto(block, data, ts, te, "escape"); }
  action esc_pre { escapeInto(block, data, ts, te, "escape_pre"); }
  action has_notextile_end { notextileEnd.hasMatch(data, p, pe) }
  action endnotes_enabled { self.callMethod(context, "endnotes_enabled?").isTrue() }
  action endnotes_disabled { !self.callMethod(context, "endnotes_enabled?").isTrue() }

  action svg_outermost { svgDepth == 1 }
  action svg_standalone { svgStandalone == 1 }
  action svg_embedded { svgStandalone == 0 }

  # conditionals
  action starts_line {
    p == orig_p || data[p - 1] == '\r' || data[p - 1] == '\n' || data[p - 1] == '\f'
  }
  action after_open_paren { p > orig_p && data[p - 1] == '(' }
  action starts_phrase {
    p == orig_p || data[p - 1] == '\r' || data[p - 1] == '\n' || data[p - 1] == '\f' || data[p - 1] == ' '
  }
  action extended { !extend.isNil() }
  action not_extended { extend.isNil() }
  action following_hash_is_ol_not_id {
    p + 1 >= pe || data[p + 1] != '#' ||
      (p + 2 < pe && (data[p + 2] == '#' || data[p + 2] == '*' || data[p + 2] == ' '))
  }


  include redcloth_common "redcloth_common.rl";

}%%;
