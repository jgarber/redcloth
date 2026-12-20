CLEAN.include [
  'tmp',
  '**/*.{o,obj,class,pdb,lib,def,exp,log,rbc}',
  'ext/redcloth_scan/**/redcloth_*.rb',
  'ext/redcloth_scan/Makefile',
]
CLOBBER.include [
  'pkg',
  '**/*.c',
  'lib/**/*.{bundle,so,o,obj,pdb,lib,def,exp,jar}',
  'lib/redcloth_scan.rb',
]

require_relative 'ragel_extension_task'

if RUBY_ENGINE == 'jruby'
  require_relative 'java_extension_task'
  Rake::JavaExtensionTask.new
else
  require 'rake/extensiontask'

  class Rake::RagelExtensionTask < Rake::ExtensionTask
    include Rake::RagelGenerationTasks

    def lang
      'c'
    end
  end

  gemspec = Gem::Specification.load(File.expand_path('../redcloth.gemspec', __dir__))
  Rake::RagelExtensionTask.new('redcloth_scan', gemspec)
end
