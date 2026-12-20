require 'spec_helper'

RSpec.describe 'HTML5 acronym rendering' do
  it 'uses abbr for the selected call and retains the legacy default' do
    doc = RedCloth.new('WHO(World Health Organisation)')

    expect(doc.to_html(:html5)).to eq(
      '<p><abbr title="World Health Organisation"><span class="caps">WHO</span></abbr></p>'
    )
    expect(doc.to_html).to eq(
      '<p><acronym title="World Health Organisation"><span class="caps">WHO</span></acronym></p>'
    )
  end

  it 'honors other rendering options and escapes the title' do
    doc = RedCloth.new('WHO(World "Health" Organisation)', [:no_span_caps])

    expect(doc.to_html(:html5)).to eq(
      '<p><abbr title="World &quot;Health&quot; Organisation">WHO</abbr></p>'
    )
  end

  it 'runs existing rules in order against the original document before rendering' do
    rules_doc = Class.new(RedCloth::TextileDoc) do
      attr_reader :rule_arguments

      def suppress_caps(document)
        (@rule_arguments ||= []) << document
        self.no_span_caps = true
      end

      def restore_caps(document)
        (@rule_arguments ||= []) << document
        self.no_span_caps = false
      end
    end
    doc = rules_doc.new('WHO(World Health Organisation)')

    expect(doc.to_html(:suppress_caps, :html5, :restore_caps, :suppress_caps)).to eq(
      '<p><abbr title="World Health Organisation">WHO</abbr></p>'
    )
    expect(doc.rule_arguments.map(&:object_id)).to eq([doc.object_id] * 3)
    expect(doc.to_html).to eq('<p><acronym title="World Health Organisation">WHO</acronym></p>')
  end
end
