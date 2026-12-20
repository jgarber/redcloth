# If this is a frozen gem in Rails 2.1 and RedCloth 3.x was already
# loaded by Rails' ActionView::Helpers::TextHelper, the user will get
# "redcloth_scan.bundle: Class is not a module (TypeError)"
# This hack is to work around that Rails loading problem.  The problem
# appears to be fixed in Edge Rails [51e4106].
Object.send(:remove_const, :RedCloth) if Object.const_defined?(:RedCloth) && RedCloth.is_a?(Class)

begin
  if RUBY_ENGINE == 'jruby'
    lib = 'redcloth_scan.jar'
    require lib
  else
    require 'rbconfig'
    conf = Object.const_get(defined?(RbConfig) ? :RbConfig : :Config)::CONFIG
    series = "#{conf['MAJOR']}.#{conf['MINOR']}"
    packaged = File.join(__dir__, series, "redcloth_scan.#{conf['DLEXT']}")
    lib = if File.file?(packaged)
      packaged
    elsif conf['arch'] =~ /mswin|mingw/
      "#{series}/redcloth_scan"
    else
      'redcloth_scan'
    end

    begin
      require lib
    rescue LoadError
      raise unless lib == "#{series}/redcloth_scan"

      lib = 'redcloth_scan'
      require lib
    end
  end
rescue LoadError => e
  e.message << %{\nCouldn't load #{lib}\nThe $LOAD_PATH was:\n#{$LOAD_PATH.join("\n")}}
  raise e
end

require 'redcloth/version'
require 'redcloth/textile_doc'
require 'redcloth/formatters/base'
require 'redcloth/formatters/html'
require 'redcloth/formatters/latex'

module RedCloth
  
  # A convenience method for creating a new TextileDoc. See
  # RedCloth::TextileDoc.
  def self.new( *args, &block )
    RedCloth::TextileDoc.new( *args, &block )
  end
  
  # Include extension modules (if any) in TextileDoc.
  def self.include(*args)
    RedCloth::TextileDoc.send(:include, *args)
  end
  
end

begin
  # Keep the explicit opt-in available even after the helpers load automatically.
  require 'redcloth/erb/util'
rescue LoadError
end
