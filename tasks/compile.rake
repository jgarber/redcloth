CLEAN.include [
  'tmp',
  '**/*.{o,obj,class,pdb,lib,def,exp,log,rbc}',
  'ext/redcloth_scan/**/redcloth_*.rb',
  'ext/redcloth_scan/Makefile',
]
CLOBBER.include [
  'pkg',
  '**/*.{c,java}',
  'lib/**/*.{bundle,so,o,obj,pdb,lib,def,exp,jar}',
  'lib/redcloth_scan.rb',
]

require 'rake/extensiontask'
require_relative 'ragel_extension_task'

gemspec = Gem::Specification.load(File.expand_path('../redcloth.gemspec', __dir__))
Rake::RagelExtensionTask.new('redcloth_scan', gemspec)
