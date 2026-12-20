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

  it "does not warn when RedCloth is loaded without using the helpers" do
    output, warnings, status = run_ruby("require 'redcloth'; puts RedCloth.new('*bold*').to_html")

    expect(status.success?).to eq(true), warnings
    expect(output).to eq("<p><strong>bold</strong></p>\n")
    expect(warnings).to be_empty
  end

  it "renders with the automatically loaded helpers and tells users how to opt in" do
    output, warnings, status = run_ruby("require 'redcloth'\n" + render_helpers)

    expect(status.success?).to eq(true), warnings
    expect(output).to eq(rendered_html)
    expect(warnings.lines.size).to eq(4)
    expect(warnings.lines.uniq).to eq([
      "RedCloth will stop loading the ERB extension by default in the next release. " \
        "Add require \"redcloth/erb\" before using textilize or t.\n"
    ])
  end

  ["require 'redcloth/erb'\n",
   "require 'redcloth'\nrequire 'redcloth/erb'\n",
   "require 'erb'\nrequire 'redcloth/erb'\n",
   "require 'redcloth/erb_extension'\n"].each do |requires|
    it "renders without warnings after #{requires.lines.map(&:strip).join(' then ')}" do
      output, warnings, status = run_ruby(requires + render_helpers)

      expect(status.success?).to eq(true), warnings
      expect(output).to eq(rendered_html)
      expect(warnings).to be_empty
    end
  end
end
