require 'erb'

class ERB
  module Util
    REDCLOTH_ERB_WARNING_MUTEX = Mutex.new
    private_constant :REDCLOTH_ERB_WARNING_MUTEX

    #
    # A utility method for transforming Textile in _s_ to HTML.
    #
    # 	require "redcloth/erb_extension"
    #
    # 	puts textilize("Isn't ERB *great*?")
    #
    # _Generates_
    #
    # 	<p>Isn&#8217;t <span class="caps">ERB</span> <strong>great</strong>?</p>
    #
    def textilize( s )
      unless ERB::Util.instance_variable_get(:@redcloth_erb_warning_suppressed)
        REDCLOTH_ERB_WARNING_MUTEX.synchronize do
          unless ERB::Util.instance_variable_get(:@redcloth_erb_warning_suppressed)
            ERB::Util.instance_variable_set(:@redcloth_erb_warning_suppressed, true)
            warn "RedCloth will stop loading the ERB extension by default in the next release. " \
                 'Add require "redcloth/erb_extension" before using textilize or t.'
          end
        end
      end

      if s && s.respond_to?(:to_s)
        RedCloth.new( s.to_s ).to_html
      end
    end

    alias t textilize
    module_function :t
    module_function :textilize

  end
end

include ERB::Util
