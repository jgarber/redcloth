require 'redcloth'
require 'redcloth/erb_util'

module ERB::Util
  @redcloth_erb_extension_explicitly_required = true
end
