require 'open3'

module Rake
  module RagelGenerationTasks
    RAGEL_INCLUDE_PATTERN = /include \w+ "([^"]+)";/
    RAGEL_COMPILERS = {
      'c' => ['ragel', '-F0'],
      'java' => ['ragel-java', '-F0']
    }.freeze
    
    attr_writer :rl_dir
    attr_writer :machines

    def rl_dir
      @rl_dir ||= 'ragel'
    end

    def machines
      @machines ||= %w[scan inline attributes]
    end
    
    def lang
      raise NotImplementedError
    end
    
    def source_files
      @source_files ||= machines.map {|m| target(m) }
    end
    
    def define
      super
      define_ragel_tasks
    end
    
    def define_ragel_tasks
      desc 'Generate the native scanner sources with Ragel'
      task :ragel => source_files

      machines.each do |machine|
        file target(machine) => ragel_sources(machine) + ragel_build_files do
          mkdir_p(File.dirname(target(machine))) unless File.directory?(File.dirname(target(machine)))
          ensure_ragel_version
          generate_scanner(machine)
        end
        
        file extconf => [target(machine)] if lang == 'c'
      end
    end

    def ragel_build_files
      [__FILE__]
    end

    def generate_scanner(machine, output = target(machine))
      sh(*RAGEL_COMPILERS.fetch(lang), '-I', rl_dir, '-o', output, lang_ragel(machine))
    end

    def target(machine)
      {
        'scan' => {
          'c'    => "#{@ext_dir}/redcloth_scan.c",
          'java' => "#{@ext_dir}/RedclothScanService.java"
        },
        'inline' => {
          'c'    => "#{@ext_dir}/redcloth_inline.c",
          'java' => "#{@ext_dir}/RedclothInline.java"
        },
        'attributes' => {
          'c'    => "#{@ext_dir}/redcloth_attributes.c",
          'java' => "#{@ext_dir}/RedclothAttributes.java"
        }
      }[machine][lang]
    end

    def lang_ragel(machine)
      "#{rl_dir}/redcloth_#{machine}.#{lang}.rl"
    end

    def ragel_sources(machine)
      deps = [lang_ragel(machine), ragel_file_dependencies(lang_ragel(machine))].flatten.dup
      deps += ["#{@ext_dir}/redcloth.h"] if lang == 'c'
      deps
      # FIXME: merge that header file into other places so it can be eliminated?
    end
    
    def ragel_file_dependencies(ragel_file)
      found = find_ragel_includes(ragel_file)
      found + found.collect {|file| ragel_file_dependencies(file)}
    end
    
    def find_ragel_includes(file)
      File.readlines(file).grep(RAGEL_INCLUDE_PATTERN) { $1 }.map do |file|
        "#{rl_dir}/#{file}"
      end
    end

    def ensure_ragel_version
      return if @ragel_version_checked

      compiler = RAGEL_COMPILERS.fetch(lang).first
      output, status = Open3.capture2e(compiler, '-v')
      version = output[/\bversion (\d+\.\d+(?:\.\d+)?)/i, 1]
      requirement = Gem::Requirement.new('~> 7.1')
      unless status.success? && version && requirement.satisfied_by?(Gem::Version.new(version))
        abort "Ragel 7.1 or later in the 7.x series is required (#{compiler}). Found: #{output.strip}"
      end
      @ragel_version_checked = true
    rescue Errno::ENOENT
      abort "Ragel 7.1 or later in the 7.x series is required. Install #{compiler} and add it to PATH."
    end
  end
end
