require 'rbconfig'
require 'tempfile'
require_relative 'spec_helper'

describe "ERB helper" do
  def run_ruby(source)
    Tempfile.create('redcloth-erb-stdout') do |stdout|
      Tempfile.create('redcloth-erb-stderr') do |stderr|
        pid = Process.spawn(RbConfig.ruby, '-I', $LOAD_PATH.join(File::PATH_SEPARATOR), '-e', source,
                            out: stdout, err: stderr)
        _, status = Process.wait2(pid)
        stdout.rewind
        stderr.rewind
        [stdout.read, stderr.read, status]
      end
    end
  end

  let(:render_helpers) do
    <<~'RUBY_SOURCE'
      puts ERB.new('<%= textilize("*bold*") %><%= t("_emphasis_") %>').result
      puts ERB::Util.textilize('*bold*')
      puts ERB::Util.t('_emphasis_')
    RUBY_SOURCE
  end

  let(:rendered_html) do
    "<p><strong>bold</strong></p><p><em>emphasis</em></p>\n" \
      "<p><strong>bold</strong></p>\n<p><em>emphasis</em></p>\n"
  end

  it "renders Textile without loading the ERB extension" do
    output, warnings, status = run_ruby(<<~'RUBY_SOURCE')
      require 'redcloth'
      abort 'RedCloth loaded ERB' if defined?(ERB)
      puts RedCloth.new('*bold*').to_html
    RUBY_SOURCE

    expect(status.success?).to eq(true), warnings
    expect(output).to eq("<p><strong>bold</strong></p>\n")
    expect(warnings).to be_empty
  end

  it "does not install the helpers when ERB is already loaded" do
    output, warnings, status = run_ruby(<<~'RUBY_SOURCE')
      require 'erb'
      require 'redcloth'
      [:textilize, :t].each do |helper|
        abort "RedCloth installed #{helper}" if ERB::Util.respond_to?(helper) || respond_to?(helper, true)
      end
    RUBY_SOURCE

    expect(status.success?).to eq(true), warnings
    expect(output).to be_empty
    expect(warnings).to be_empty
  end

  it "loads textilize without the alias through the ERB extension" do
    output, warnings, status = run_ruby(<<~'RUBY_SOURCE')
      require 'redcloth/erb_extension'
      abort 'RedCloth installed the t alias' if ERB::Util.respond_to?(:t) || respond_to?(:t, true)
      puts ERB.new('<%= textilize("*bold*") %>').result
    RUBY_SOURCE

    expect(status.success?).to eq(true), warnings
    expect(output).to eq("<p><strong>bold</strong></p>\n")
    expect(warnings).to be_empty
  end

  ["require 'redcloth/erb_alias_extension'\n",
   "require 'redcloth'\nrequire 'redcloth/erb_alias_extension'\n",
   "require 'erb'\nrequire 'redcloth/erb_alias_extension'\n"].each do |requires|
    it "renders without warnings after #{requires.lines.map(&:strip).join(' then ')}" do
      output, warnings, status = run_ruby(requires + render_helpers)

      expect(status.success?).to eq(true), warnings
      expect(output).to eq(rendered_html)
      expect(warnings).to be_empty
    end
  end
end
