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
  require_relative 'compact_c_tables'

  class Rake::RagelExtensionTask < Rake::ExtensionTask
    include Rake::RagelGenerationTasks

    def lang
      'c'
    end

    def ragel_build_files
      super + [__FILE__, File.expand_path('compact_c_tables.rb', __dir__)]
    end

    def generate_scanner(machine)
      super
      return if machine == 'attributes'

      path = target(machine)
      File.write(path, CompactCTables.pack(File.read(path)))
    end
  end

  gemspec = Gem::Specification.load(File.expand_path('../redcloth.gemspec', __dir__))
  Rake::RagelExtensionTask.new('redcloth_scan', gemspec)
end
