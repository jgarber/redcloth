# -*- encoding: utf-8 -*-
# Bundler can evaluate this gemspec before the scanner has loaded.
version_file = File.expand_path('lib/redcloth/version.rb', __dir__)
metadata = Module.new
metadata.module_eval(File.read(version_file), version_file)
redcloth = metadata.const_get(:RedCloth, false)

Gem::Specification.new do |s|
  s.name        = "RedCloth"
  s.version     = redcloth::VERSION.to_s
  s.authors     = ["Jason Garber", "Joshua Siler", "Ola Bini", "Helio Cola"]
  s.description = "Textile parser for Ruby."
  s.summary     = redcloth::SUMMARY
  s.homepage    = "https://github.com/jgarber/redcloth"
  s.license = "MIT"

  s.platform = 'ruby'
  s.required_ruby_version = Gem::Requirement.new(">= 2.4")

  if s.respond_to?(:metadata=)
    s.metadata = {
      "bug_tracker_uri" => "https://github.com/jgarber/redcloth/issues",
      "changelog_uri" => "https://github.com/jgarber/redcloth/blob/master/CHANGELOG",
      "source_code_uri" => "https://github.com/jgarber/redcloth"
    }
  end

  s.files            = Dir['.gemtest', '.rspec', 'CHANGELOG', 'LICENSE.txt', 'Gemfile', 'README.textile', 'Rakefile', 'doc/**/*', 'bin/**/*', 'lib/**/*', 'redcloth.gemspec', 'spec/**/*', 'tasks/**/*']
  s.test_files       = Dir['spec/**/*']
  s.executables      = ['redcloth']
  s.extra_rdoc_files = ["LICENSE.txt", "CHANGELOG"]
  s.rdoc_options     = ["--charset=UTF-8", "--line-numbers", "--inline-source", "--title", "RedCloth"]
  s.require_paths   += ["lib/case_sensitive_require", "ext"]

  s.files -= Dir['doc/site/**/*']
  s.files -= Dir['lib/**/*.bundle']
  s.files -= Dir['lib/**/*.so']
  s.files -= Dir['lib/**/*.jar']

  s.files += %w[attributes inline scan].map {|f| "ext/redcloth_scan/redcloth_#{f}.c"}
  s.files += ["ext/redcloth_scan/redcloth.h"]
  s.extensions = Dir['ext/**/extconf.rb']

  s.add_development_dependency('bundler', '> 1.3.4')
  s.add_development_dependency('rake', '~> 13')
  s.add_development_dependency('rspec', '~> 3.12')
  s.add_development_dependency('diff-lcs', '~> 1.5')

  s.post_install_message = %q{
    ERB helpers are opt-in. Require redcloth/erb_extension for textilize
    or redcloth/erb_alias_extension for textilize and t.
    See https://github.com/jgarber/redcloth#erb-helpers
  }

end
