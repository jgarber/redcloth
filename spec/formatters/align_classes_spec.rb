require 'spec_helper'

RSpec.describe 'image alignment classes' do
  it 'places the alignment on the image for the selected call and retains the legacy float' do
    doc = RedCloth.new('!>/photo.png!')

    expect(doc.to_html(:align_classes)).to eq(
      '<p><img src="/photo.png" class="align-right" alt="" /></p>'
    )
    expect(doc.to_html).to eq(
      '<p style="float:right;"><img src="/photo.png" alt="" /></p>'
    )
  end

  it 'aligns inline and linked images and preserves author classes' do
    doc = RedCloth.new('Photos !<(thumb wide)/left.png! [!=/center.png!:https://example.com/]')

    expect(doc.to_html(:align_classes)).to eq(
      '<p>Photos <img src="/left.png" class="thumb wide align-left" alt="" /> ' \
      '<a href="https://example.com/"><img src="/center.png" class="align-center" alt="" /></a></p>'
    )
  end

  it 'honors class filtering and keeps explicit block styles' do
    doc = RedCloth.new('p{float:left}. !>/photo.png!', [:filter_classes])

    expect(doc.to_html(:align_classes)).to eq(
      '<p style="float:left;"><img src="/photo.png" alt="" /></p>'
    )
  end

  it 'can use both call-scoped options without changing the next default render' do
    doc = RedCloth.new('WHO(World Health Organisation) !>/photo.png!', [:no_span_caps])

    expect(doc.to_html(:html5, :align_classes)).to eq(
      '<p><abbr title="World Health Organisation">WHO</abbr> ' \
      '<img src="/photo.png" class="align-right" alt="" /></p>'
    )
    expect(doc.to_html).to eq(
      '<p><acronym title="World Health Organisation">WHO</acronym> <img src="/photo.png" alt="" /></p>'
    )
  end
end
