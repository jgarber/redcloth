require 'java'
require 'rubygems/package'
require 'rake/tasklib'
require 'tmpdir'

module Rake
  class JavaExtensionTask < TaskLib
    include RagelGenerationTasks

    JAR = 'lib/redcloth_scan.jar'
    RAGEL_TABLE = /^[ \t]*private static (byte|char|short|int|long) +(_redcloth_\w+) \[\] = \{([\dL+\-,\s]+)\};/
    TABLE_CHUNK_SIZE = 8_000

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

    def ragel_build_files
      super + [__FILE__]
    end

    def generate_scanner(machine)
      # Ragel 7 emits literal Java arrays that can overflow the JVM's 64 KiB
      # limit for class initializers. Restore the chunked layout of Ragel 6.
      Dir.mktmpdir('ragel-', @ext_dir) do |directory|
        java_file = File.join(directory, File.basename(target(machine)))
        super(machine, java_file)
        scanner = File.read(java_file)
        scanner.gsub!(RAGEL_TABLE) do
          type, name, values = Regexp.last_match.captures
          chunked_table(type, name, values.split(',').map(&:strip).reject(&:empty?))
        end
        File.write(java_file, scanner)
        mv java_file, target(machine)
      end
    end

    def chunked_table(type, name, values)
      chunks = values.each_slice(TABLE_CHUNK_SIZE).to_a
      methods = chunks.map.with_index do |chunk, index|
        <<~JAVA
          private static #{type}[] init#{name}_#{index}() {
            return new #{type}[] { #{chunk.join(', ')} };
          }
        JAVA
      end

      if chunks.size == 1
        methods << "private static final #{type}[] #{name} = init#{name}_0();"
      else
        methods << "private static #{type}[] init#{name}() {"
        methods << "  #{type}[] table = new #{type}[#{values.size}];"
        chunks.each_with_index do |chunk, index|
          methods << "  System.arraycopy(init#{name}_#{index}(), 0, table, #{index * TABLE_CHUNK_SIZE}, #{chunk.size});"
        end
        methods << "  return table;"
        methods << "}"
        methods << "private static final #{type}[] #{name} = init#{name}();"
      end

      methods.join("\n")
    end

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
