# frozen_string_literal: true

require 'nokogiri'
require 'set'
require 'stringio'
require 'zip'

module ProposalTemplates
  class DocxTemplateRenderer
    WORD_NAMESPACE = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'
    NAMESPACES = {'w' => WORD_NAMESPACE}.freeze
    PLACEHOLDER_PATTERN = /\[\[([A-Za-z][A-Za-z0-9_.]*)\]\]/
    TEXT_PART_PATTERN = %r{\Aword/(?:document|header\d+|footer\d+)\.xml\z}

    def initialize(template_path)
      @template_path = template_path
    end

    def render(fields:, items: [], taxes: [], terms: [], remove_empty_collections: [])
      collections = {
        'Items' => normalize_records(items),
        'Taxes' => normalize_records(taxes),
        'Terms' => normalize_records(terms)
      }
      field_values = stringify_hash(fields)
      empty_collections = Array(remove_empty_collections).map(&:to_s).to_set

      buffer = Zip::OutputStream.write_buffer do |output|
        Zip::File.open(@template_path) do |archive|
          archive.each do |entry|
            output.put_next_entry(entry.name, entry.comment, entry.extra, entry.compression_method)
            content = entry.get_input_stream(&:read)
            content = render_text_part(content, field_values, collections, empty_collections) if TEXT_PART_PATTERN.match?(entry.name)
            content = remove_automatic_field_updates(content) if entry.name == 'word/settings.xml'
            output.write(content)
          end
        end
      end

      buffer.rewind
      buffer.read
    end

    private

    def render_text_part(content, fields, collections, remove_empty_collections)
      document = Nokogiri::XML(content) { |config| config.strict.nonet }
      expand_repeating_rows(document, collections, remove_empty_collections)
      expand_repeating_paragraphs(document, collections, remove_empty_collections)
      document.xpath('//w:p', NAMESPACES).each { |paragraph| replace_placeholders(paragraph, fields) }

      document.to_xml(save_with: Nokogiri::XML::Node::SaveOptions::AS_XML)
    end

    def expand_repeating_rows(document, collections, remove_empty_collections)
      document.xpath('//w:tr', NAMESPACES).to_a.each do |row|
        collection_name = collection_name_for(row)
        next unless collection_name

        records = collections.fetch(collection_name, [])
        if records.empty?
          row.remove if remove_empty_collections.include?(collection_name)
          next
        end

        records.each do |record|
          copy = row.dup(1)
          copy.xpath('.//w:p', NAMESPACES).each do |paragraph|
            replace_placeholders(paragraph, prefixed_record(collection_name, record), keep_blank: false)
          end
          row.add_previous_sibling(copy)
        end
        row.remove
      end
    end

    def expand_repeating_paragraphs(document, collections, remove_empty_collections)
      document.xpath('//w:p[not(ancestor::w:tr)]', NAMESPACES).to_a.each do |paragraph|
        collection_name = collection_name_for(paragraph)
        next unless collection_name

        records = collections.fetch(collection_name, [])
        if records.empty?
          paragraph.remove if remove_empty_collections.include?(collection_name)
          next
        end

        records.each do |record|
          copy = paragraph.dup(1)
          replace_placeholders(copy, prefixed_record(collection_name, record), keep_blank: false)
          paragraph.add_previous_sibling(copy)
        end
        paragraph.remove
      end
    end

    def collection_name_for(node)
      text_nodes = node.name == 'p' ? own_text_nodes(node) : node.xpath('.//w:t', NAMESPACES)
      match = text_nodes.map(&:text).join.match(/\[\[(Items|Taxes|Terms)\.[A-Za-z0-9_]+\]\]/)
      match&.[](1)
    end

    # text box paragraphs nested inside this one are rendered on their own
    def own_text_nodes(paragraph)
      depth = paragraph.xpath('count(ancestor::w:p)', NAMESPACES).to_i
      paragraph.xpath(".//w:t[count(ancestor::w:p) = #{depth + 1}]", NAMESPACES).to_a
    end

    # Only the w:t nodes a [[marker]] spans change, so other runs keep their formatting and order.
    def replace_placeholders(paragraph, values, keep_blank: true)
      nodes = own_text_nodes(paragraph)
      return if nodes.empty?

      texts = nodes.map(&:text)
      node_starts = texts.each_with_object([0]) { |text, starts| starts << starts.last + text.length }
      matches = []
      texts.join.scan(PLACEHOLDER_PATTERN) { matches << Regexp.last_match }

      # last match first, so earlier offsets stay valid
      matches.reverse_each do |match|
        next unless replacement_value?(values, match[1], keep_blank)

        first = (0...nodes.size).find { |index| match.begin(0) < node_starts[index + 1] }
        last = (0...nodes.size).find { |index| match.end(0) <= node_starts[index + 1] }
        head = texts[first][0, match.begin(0) - node_starts[first]]
        tail = texts[last][(match.end(0) - node_starts[last])..]
        (first + 1..last).each { |index| texts[index] = '' }
        texts[first] = head + values[match[1]].to_s
        texts[last] += tail
      end

      nodes.each_with_index { |node, index| write_text(node, texts[index]) unless node.text == texts[index] }
    end

    # Word ignores "\n" inside w:t, so each extra line goes after a w:br
    def write_text(node, text)
      lines = text.split(/\r?\n/, -1)
      node.content = lines.first.to_s
      node['xml:space'] = 'preserve'
      lines.drop(1).each do |line|
        line_break = Nokogiri::XML::Node.new('br', node.document)
        line_node = Nokogiri::XML::Node.new('t', node.document)
        [line_break, line_node].each { |element| element.namespace = node.namespace }
        line_node['xml:space'] = 'preserve'
        line_node.content = line
        node.add_next_sibling(line_break)
        line_break.add_next_sibling(line_node)
        node = line_node
      end
    end

    def prefixed_record(collection_name, record)
      record.to_h.each_with_object({}) do |(key, value), values|
        values["#{collection_name}.#{key}"] = value
      end
    end

    # blank top-level fields keep their [[marker]] for the user to fill in Word; blank row data is just cleared
    def replacement_value?(values, key, keep_blank)
      values.key?(key) && !(keep_blank && values[key].to_s.strip.empty?)
    end

    def normalize_records(records)
      Array(records).map { |record| stringify_hash(record.to_h) }
    end

    def stringify_hash(hash)
      hash.to_h.each_with_object({}) { |(key, value), values| values[key.to_s] = value.to_s }
    end

    def remove_automatic_field_updates(content)
      document = Nokogiri::XML(content) { |config| config.strict.nonet }
      root = document.root
      root.xpath('./w:updateFields', NAMESPACES).remove
      document.to_xml(save_with: Nokogiri::XML::Node::SaveOptions::AS_XML)
    end
  end
end
