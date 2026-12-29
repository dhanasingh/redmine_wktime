# frozen_string_literal: true

module ProposalTemplates
  class DocxTemplateRegistry
    Template = Struct.new(:id, :name, :path, keyword_init: true)

    class UnknownTemplate < StandardError; end

    ID_PATTERN = /\A[a-z0-9][a-z0-9_-]*\z/
    MODULE_PATTERN = /\A[a-z0-9][a-z0-9_]*\z/

    # templates live in <root>/<module>/*.docx
    def initialize(module_name, root: File.join(__dir__, 'templates'))
      @module_name = module_name.to_s
      @root = root
      raise ArgumentError, 'Invalid proposal template module' unless MODULE_PATTERN.match?(@module_name)
    end

    def all
      return [] unless Dir.exist?(template_directory)

      Dir.glob(File.join(template_directory, '*.docx')).filter_map do |path|
        filename = File.basename(path, '.docx')
        next if filename.start_with?('~$')

        id = template_id(filename)
        next unless ID_PATTERN.match?(id)

        Template.new(id: id, name: template_name(filename), path: path)
      end.sort_by { |template| template.name.downcase }
    end

    def fetch(id)
      template_id = id.to_s
      template_id = all.first&.id.to_s if template_id.empty?

      unless ID_PATTERN.match?(template_id)
        raise UnknownTemplate, "Unknown DOCX proposal template: #{template_id}"
      end

      all.find { |template| template.id == template_id } ||
        raise(UnknownTemplate, "Unknown DOCX proposal template: #{template_id}")
    end

    private

    def template_directory
      File.join(@root, @module_name)
    end

    def template_name(id)
      id.tr('_-', ' ').split.map { |word| word == word.upcase ? word : word.capitalize }.join(' ')
    end

    def template_id(filename)
      filename.to_s.downcase
        .gsub(/[^a-z0-9]+/, '_')
        .gsub(/\A_+|_+\z/, '')
    end
  end
end
