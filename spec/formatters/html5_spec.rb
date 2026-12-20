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
end
