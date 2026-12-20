module RedCloth::Formatters
  module HTML
    class Endnotes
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

      def render(html)
        ends_with_token = html.match?(/#{@pattern}\z/)
        html = html.gsub(/#{@pattern}(\n?)/) do |marker|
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

        html = html.gsub(/#{@pattern}(\n?)/) do |marker|
          type, options = @tokens.fetch(Regexp.last_match(1).to_i)
          newline = Regexp.last_match(2)
          next marker unless type == :list

          list = render_list(options)
          list.empty? ? list : list + newline
        end

        html.gsub!(@pattern) do
          _, options = @tokens.fetch(Regexp.last_match(1).to_i)
          render_reference(options)
        end
        html.chomp! if ends_with_token
        html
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
        attributes = attributes_for(options, id: @anchored_references[id] ? nil : id)
        @anchored_references[id] = true
        text = options[:no_link] ? number : %(<a href="#note-#{number}">#{number}</a>)
        "<sup#{attributes}>#{text}</sup>"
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
          attributes = attributes_for(definition || {}, id: id)
          links = backlinks(label, definition, options)
          body = definition ? definition[:text] : "Undefined Note [##{label}]."
          "\t<li#{attributes}>#{links}#{body}</li>\n"
        end
        "<ol#{attributes_for(options)}>\n#{items.join}</ol>"
      end

      def backlinks(label, definition, options)
        references = @references.fetch(label, [])
        mode = definition&.fetch(:backlinks, nil) || options[:backlinks]
        return "" if references.empty? || mode == "!"

        references = references.first(1) if mode == "^"
        character = options[:start_char] || "a"
        references.map do |reference|
          id = "noteref-#{@numbers.fetch(label)}-#{reference[:position]}"
          link = %(<sup><a href="##{id}">#{character}</a></sup> )
          character = character.succ
          link
        end.join
      end

      def attributes_for(options, id: nil)
        attributes = @formatter.send(:pba, options.dup.tap { |copy| copy.delete(:id) if id || options[:label] })
        id ? %( id="#{id}"#{attributes}) : attributes
      end
    end
  end
end
