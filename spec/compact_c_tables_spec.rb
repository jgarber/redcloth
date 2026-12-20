require_relative '../tasks/compact_c_tables'

describe CompactCTables do
  let(:scanner) do
    <<~C
      static const int _redcloth_scan_index_offsets[] = {0, 0, 3, 6, 0};
      static const short _redcloth_scan_indices[] = {8, 9, 8, 3, 4, 3, 5, 5, 0};
      const short * _inds;
      _inds = ( _redcloth_scan_indices + (_redcloth_scan_index_offsets[cs]));
      _trans = (unsigned int)(*( _inds + (int)( _ic - (int)(*( _keys)) ) ));
    C
  end

  def table(source, name)
    source[/_#{name}\[\] = \{([^}]+)\}/, 1].scan(/\d+/).map(&:to_i)
  end

  it "shares patterns across rows while keeping each state's transition IDs" do
    packed = described_class.pack(scanner)
    expect(table(packed, 'index_offsets')).to eq([0, 0, 2, 4])
    expect(table(packed, 'indices')).to eq([8, 9, 3, 4, 5])
    expect(table(packed, 'pattern_offsets')).to eq([0, 0, 0, 3])
    expect(table(packed, 'slots')).to eq([0, 1, 0, 0, 0])
  end

  it "leaves the whole scanner untouched if the lookup changes" do
    unknown = scanner.sub('_inds + (int)', '_inds + (long)')
    expect(described_class.pack(unknown)).to eq(unknown)
  end
end
