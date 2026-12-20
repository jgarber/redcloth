require 'redcloth'
require 'redcloth/erb/util'

module ERB::Util
  @redcloth_erb_extension_explicitly_required = true
end
