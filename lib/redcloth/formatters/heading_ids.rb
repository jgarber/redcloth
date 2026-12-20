require 'json'

module RedCloth::Formatters::HTML
  class HeadingIds
    DATA = JSON.parse(File.read(File.join(__dir__, 'heading_id_data.json'), encoding: 'UTF-8'))
    ENTITIES = DATA.fetch('entities')
    EMOJI = DATA.fetch('emoji')

    ATTRIBUTES = /(?:[^<>"']++|"[^"<]*+"|'[^'<]*+')*+/
    OPEN_TAG = /\A<[a-z][a-z\d:_-]*(?=[\s\/>])(#{ATTRIBUTES})>/i
    MARKUP = /<!--.*?(?:-->|\z)|<(script|style)(?=[\s>])#{ATTRIBUTES}>.*?(?:<\/\1\s*>|\z)|<\/?[a-z][a-z\d:_-]*(?=[\s\/>])#{ATTRIBUTES}>/im
    ATTRIBUTE = /\s+([^\s=\/]+)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s]+)))?/

    def initialize
      # Just the placeholders in the final HTML survive a scan repeated for link aliases.
      @prefix = " data-redcloth-heading-#{Random.urandom(12).unpack1('H*')}=\""
      @placeholder = /#{Regexp.escape(@prefix)}(\d+)"/
      @titles = []
    end

    def placeholder(title)
      index = @titles.length
      @titles << title
      "#{@prefix}#{index}\""
    end

    def apply(html)
      # Reserve explicit IDs even when their elements follow the generated headings.
      used = explicit_ids(html)
      html.gsub(@placeholder) do
        title = @titles.fetch(Regexp.last_match(1).to_i)
        base = slug(title)
        id = base
        suffix = used.fetch(base, 0)
        while used.key?(id)
          suffix += 1
          id = "#{base}-#{suffix}"
        end
        used[base] = suffix
        used[id] = 0
        encoded_id = id.encode(html.encoding, fallback: ->(char) { "&#{char.ord};" })
        %( id="#{encoded_id}")
      end
    end

    private

    def explicit_ids(html)
      ids = {}
      html.to_enum(:scan, MARKUP).each do
        tag = OPEN_TAG.match(Regexp.last_match(0))
        next unless tag

        tag[1].scan(ATTRIBUTE) do |name, double_quoted, single_quoted, bare|
          next unless name.casecmp('id').zero?

          value = double_quoted || single_quoted || bare
          ids[decode_entities(utf8(value))] = 0 if value
          break
        end
      end
      ids
    end

    def slug(title)
      text = utf8(title).gsub(/<sup class="footnote"[^<>]*>[^<]*(?:<a\b[^<>]*>[^<]*<\/a>)?[^<]*<\/sup>/i, '')
      text.gsub!(MARKUP) { |tag| tag.match?(/\A<br(?=[\s\/>])/i) ? ' ' : '' }
      text = decode_entities(text).gsub(/\A[[:space:]]+|[[:space:]]+\z/, '')
      text = text.delete("\uFE0E\uFE0F").gsub(/\X/) { |character| EMOJI.fetch(character, character) }
      id = text.downcase.gsub(/[^\p{Alphabetic}\p{Nd}\p{Nl}\p{M}\p{Pc} -]/, '').tr(' ', '-')
      id.empty? ? 'section' : id
    end

    def decode_entities(text)
      text.gsub(/&(?:\#([0-9]+)|\#[xX]([0-9A-Fa-f]+)|([A-Za-z][A-Za-z0-9]*));/) do |reference|
        decimal, hex, name = Regexp.last_match.captures
        next ENTITIES.fetch(name, reference) if name

        digits = (decimal || hex).sub(/\A0+/, '')
        next "\uFFFD" if digits.length > (decimal ? 7 : 6)

        codepoint = digits.to_i(decimal ? 10 : 16)
        if codepoint.zero? || codepoint > 0x10ffff || (0xd800..0xdfff).cover?(codepoint)
          "\uFFFD"
        else
          codepoint.chr(Encoding::UTF_8)
        end
      end
    end

    def utf8(text)
      text.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    end
  end
  private_constant :HeadingIds
end
