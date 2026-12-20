# Ragel -F0 gives every state a row of transition IDs. Many rows use the
# same pattern with different IDs. For example, [8, 9, 8] and [3, 4, 3]
# can share [0, 1, 0] and keep just [8, 9] and [3, 4] respectively.
module CompactCTables
  def self.pack(source)
    offsets = source.match(/static const int (_redcloth_\w+)_index_offsets\[\] = \{([\d,\s]+)\};/)
    return source unless offsets

    name = offsets[1]
    indices = source.match(/static const short #{name}_indices\[\] = \{([\d,\s]+)\};/)
    return source unless indices

    # Keep the original scanner if Ragel changes the generated lookup.
    lookup = '(*( _inds + (int)( _ic - (int)(*( _keys)) ) ))'
    return source unless source.scan(lookup).size == 1 && source.scan('_inds').size == 3

    starts = offsets[2].scan(/\d+/).map(&:to_i)
    values = indices[1].scan(/\d+/).map(&:to_i)
    # Both arrays have a trailing zero sentinel.
    return source unless starts.first == 0 && starts.last == 0 && values.last == 0
    values.pop
    starts[-1] = values.size

    patterns = {}
    slots = []
    pattern_offsets = []
    transitions = []
    row_offsets = []
    starts.each_cons(2) do |start, finish|
      return source unless start <= finish && finish <= values.size

      row = {}
      pattern = values[start...finish].map { |id| row[id] ||= row.size }
      return source if row.size > 256

      unless patterns.key?(pattern)
        patterns[pattern] = slots.size
        slots.concat(pattern)
      end
      pattern_offsets << patterns[pattern]
      row_offsets << transitions.size
      transitions.concat(row.keys)
    end
    return source if slots.empty? || slots.size > 65_535 || transitions.size > 65_535

    source.sub(offsets[0], array('unsigned short', "#{name}_index_offsets", row_offsets))
          .sub(indices[0], [
            array('short', "#{name}_indices", transitions),
            array('unsigned short', "#{name}_pattern_offsets", pattern_offsets),
            array('unsigned char', "#{name}_slots", slots)
          ].join("\n"))
          .sub(lookup, "_inds[#{name}_slots[#{name}_pattern_offsets[cs] + _ic - *_keys]]")
  end

  def self.array(type, name, values)
    rows = values.each_slice(16).map { |row| row.join(', ') }
    "static const #{type} #{name}[] = {\n#{rows.join(",\n")}\n};"
  end
end
