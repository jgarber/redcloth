module RedCloth
  module VERSION
    MAJOR = 4
    MINOR = 4
    TINY  = 0
    PRERELEASE = 'pre.1'

    STRING = [MAJOR, MINOR, TINY, PRERELEASE].compact.join('.')
    TAG = "REL_#{STRING}".upcase.gsub(/\.|-/, '_')
    FULL_VERSION = STRING

    class << self
      def to_s
        STRING
      end
      
      def ==(arg)
        STRING == arg
      end
    end
  end
  
  NAME = "RedCloth"
  GEM_NAME = NAME
  URL  = "https://github.com/jgarber/redcloth"
  description = "Textile parser for Ruby."

  if RedCloth.const_defined?(:EXTENSION_LANGUAGE)
    SUMMARY = "#{NAME}-#{VERSION::FULL_VERSION}-#{EXTENSION_LANGUAGE}"
  else
    SUMMARY = "#{NAME}-#{VERSION::FULL_VERSION}"
  end
  DESCRIPTION = SUMMARY + " - #{description}\n#{URL}"
end
