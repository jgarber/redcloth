module RedCloth::Formatters
  module Endnotes
    def endnote_reference(opts)
      endnotes.token(:reference, opts)
    end

    def endnote_definition(opts)
      endnotes.token(:definition, opts) + "\n"
    end

    def endnote_list(opts)
      endnotes.token(:list, opts) + "\n"
    end

    private

    def endnotes_enabled?
      !lite_mode
    end

    def endnotes
      @endnotes ||= Document.new(self)
    end

    def text_without_endnotes(text)
      @endnotes ? @endnotes.without_tokens(text) : text
    end

    def finish_transform(text)
      @endnotes ? @endnotes.render(text) : text
    end

    class Document
      def initialize(formatter)
        @formatter = formatter
        # Scanner passes can be discarded when resolving link aliases. Only tokens
        # in the final output and in its note definitions participate in numbering.
        @tokens = []
        @prefix = "\x01#{Random.urandom(12).unpack1('H*')}:"
        @pattern = /#{Regexp.escape(@prefix)}(\d+)\x02/
        @definitions = {}
        @references = {}
        @anchored_notes = {}
        @anchored_references = {}
      end

      def token(type, options)
        index = @tokens.length
        @tokens << [type, options]
        "#{@prefix}#{index}\x02"
      end

      def without_tokens(text)
        text.gsub(@pattern, '')
      end

      def render(output)
        ends_with_token = output.match?(/#{@pattern}\z/)
        output = output.gsub(/#{@pattern}(\n?)/) do |marker|
          type, options = @tokens.fetch(Regexp.last_match(1).to_i)
          case type
          when :definition then collect_definition(options)
          when :reference
            collect_reference(options)
            marker
          else marker
          end
        end

        @numbers = @references.keys.each_with_index.to_h { |label, index| [label, index + 1] }

        output = output.gsub(/#{@pattern}(\n?)/) do |marker|
          type, options = @tokens.fetch(Regexp.last_match(1).to_i)
          newline = Regexp.last_match(2)
          next marker unless type == :list

          list = render_list(options)
          list.empty? ? list : list + newline
        end

        output.gsub!(@pattern) do
          _, options = @tokens.fetch(Regexp.last_match(1).to_i)
          render_reference(options)
        end
        output.chomp! if ends_with_token
        output
      end

      private

      def collect_definition(options)
        unless @definitions.key?(options[:label])
          @definitions[options[:label]] = options
          options[:text].scan(@pattern) do |index|
            _, reference = @tokens.fetch(index.first.to_i)
            collect_reference(reference)
          end
        end
        ""
      end

      def collect_reference(options)
        references = (@references[options[:label]] ||= [])
        options[:position] = references.length + 1
        references << options
      end

      def render_reference(options)
        number = @numbers.fetch(options[:label])
        id = "noteref-#{number}-#{options[:position]}"
        anchor = id unless @anchored_references[id]
        @anchored_references[id] = true
        destination = "note-#{number}" unless options[:no_link]
        @formatter.send(:format_endnote_reference, number, anchor, destination, options)
      end

      def render_list(options)
        labels = @references.keys
        labels |= @definitions.keys if options[:include_unused]
        return "" if labels.empty?

        items = labels.map do |label|
          number = @numbers[label]
          definition = @definitions[label]
          id = "note-#{number}" if number && !@anchored_notes[label]
          @anchored_notes[label] = true
          body = definition ? definition[:text] : @formatter.send(:escape, "Undefined Note [##{label}].")
          body = backlinks(label, definition, options) + body
          @formatter.send(:format_endnote_item, body, id, definition || {})
        end
        @formatter.send(:format_endnote_list, items, options)
      end

      def backlinks(label, definition, options)
        references = @references.fetch(label, [])
        mode = definition&.fetch(:backlinks, nil) || options[:backlinks]
        return "" if references.empty? || mode == "!"

        references = references.first(1) if mode == "^"
        character = options[:start_char] || "a"
        references.map do |reference|
          id = "noteref-#{@numbers.fetch(label)}-#{reference[:position]}"
          link = @formatter.send(:format_endnote_backlink, id, character)
          character = character.succ
          link
        end.join
      end
    end
    private_constant :Document
  end
end
