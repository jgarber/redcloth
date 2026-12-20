require 'java'
require 'rubygems/package'
require 'rake/tasklib'
require 'tmpdir'

module Rake
  class JavaExtensionTask < TaskLib
    include RagelGenerationTasks

    JAR = 'lib/redcloth_scan.jar'

    def initialize
      @ext_dir = 'tmp/redcloth-java'
      define_ragel_tasks

      file JAR => [*source_files, __FILE__] do
        compile_jar
      end

      desc 'Compile the Java scanner extension'
      task :compile => JAR

      namespace :package do
        desc 'Build the precompiled Java gem in pkg/'
        task :java => :compile do
          package_gem
        end
      end
    end

    def lang
      'java'
    end

    private

    def compile_jar
      jruby_location = Java::OrgJruby::Ruby.java_class.protection_domain.code_source.location
      jruby_jar = Java::JavaIo::File.new(jruby_location.to_uri).path
      classpath = [jruby_jar, Java::JavaLang::System.get_property('java.class.path')].join(File::PATH_SEPARATOR)

      Dir.mktmpdir('redcloth-java-', @ext_dir) do |directory|
        classes = File.join(directory, 'classes')
        jar = File.join(directory, 'redcloth_scan.jar')
        mkdir_p classes
        sh java_tool('javac'), '--release', '21', '-classpath', classpath, '-d', classes, *source_files
        sh java_tool('jar'), '--create', '--file', jar, '-C', classes, '.'
        mv jar, JAR
      end
    end

    def java_tool(name)
      java_home = ENV['JAVA_HOME']
      java_home && !java_home.empty? ? File.join(java_home, 'bin', name) : name
    end

    def package_gem
      spec = Gem::Specification.load('redcloth.gemspec')
      spec.platform = 'java'
      spec.required_ruby_version = '>= 4.0'
      spec.extensions = []
      spec.require_paths -= ['ext']
      spec.files = spec.files.reject { |path| path.start_with?('ext/') } + [JAR]

      mkdir_p 'pkg'
      Gem::Package.build(spec, false, false, File.join('pkg', "#{spec.full_name}.gem"))
    end
  end
end
