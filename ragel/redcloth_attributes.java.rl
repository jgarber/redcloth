/*
 * redcloth_attributes.java.rl
 *
 * Copyright (C) 2009 Jason Garber
 */
import org.jruby.RubyHash;
import org.jruby.RubyString;
import org.jruby.runtime.builtin.IRubyObject;
import org.jruby.util.ByteList;

public class RedclothAttributes extends RedclothScanService.Base {

%%{

  machine redcloth_attributes;
  alphtype char;
  getkey (data[p] & 0xff);
  include redcloth_common "redcloth_common.java.rl";
  include redcloth_attributes "redcloth_attributes.rl";

}%%

%% write data nofinal;

  private RedclothAttributes(IRubyObject self, ByteList input) {
    super(self, input.getUnsafeBytes(), input.begin(), input.realSize());
    CLEAR_REGS();
  }

  private RubyHash scan(int machine) {
    %% write init;
    cs = machine;

    %% write exec;

    return regs;
  }

  static RubyHash attributes(IRubyObject self, IRubyObject string) {
    ByteList input = RubyString.stringValue(string).getByteList();
    return new RedclothAttributes(self, input).scan(redcloth_attributes_en_inline);
  }

  static RubyHash linkAttributes(IRubyObject self, IRubyObject string) {
    ByteList input = RubyString.stringValue(string).getByteList();
    return new RedclothAttributes(self, input).scan(redcloth_attributes_en_link_says);
  }
}
