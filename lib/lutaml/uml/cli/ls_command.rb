# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # LsCommand lists elements in repository.
      class LsCommand
        include SharedHelpers

        ELEMENT_TYPES = %w[packages classes diagrams all].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          List elements at the specified path in the repository.

          Examples:
            lutaml uml ls model.lur                    # List top-level packages
            lutaml uml ls model.lur ModelRoot::Core    # List in Core package
            lutaml uml ls model.lur --type classes     # List all classes
            lutaml uml ls model.lur --type diagrams    # List all diagrams
            lutaml uml ls model.lur --filter Street    # Only names matching
          DESC

          thor_class.option :type, type: :string, default: "packages",
                                   desc: "Element type " \
                                         "(packages|classes|diagrams|all)"
          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format " \
                                           "(text|table|yaml|json)"
          thor_class.option :filter, type: :string,
                                     desc: "Only list names matching this " \
                                           "pattern (case-insensitive)"
          thor_class.option :recursive, aliases: "-r", type: :boolean,
                                        default: false,
                                        desc: "Include nested elements"
        end

        def run(lur_path, path = nil)
          guard("List") do
            type = options[:type].downcase
            unless ELEMENT_TYPES.include?(type)
              raise Thor::Error, "Unknown type: #{options[:type]} " \
                                 "(#{ELEMENT_TYPES.join('|')})"
            end

            repository = load_repository(lur_path)
            names = list_elements(repository, normalize_path(path), type)
              .select { |element| matches_filter?(element) }
              .map { |element| element.name || element.to_s }

            if names.empty?
              puts OutputFormatter.warning("No #{type} found")
            else
              puts OutputFormatter.format(names, format: options[:format])
            end
          end
        end

        private

        def list_elements(repository, path, type)
          case type
          when "packages"
            repository.list_packages(path, recursive: options[:recursive])
          when "classes"
            repository.classes_in_package(path,
                                          recursive: options[:recursive])
          when "diagrams"
            if path == "ModelRoot"
              repository.all_diagrams
            else
              repository.diagrams_in_package(path)
            end
          else
            list_elements(repository, path, "packages") +
              list_elements(repository, path, "classes") +
              list_elements(repository, path, "diagrams")
          end
        end

        def matches_filter?(element)
          return true unless options[:filter]

          element.name.to_s.match?(Regexp.new(options[:filter],
                                              Regexp::IGNORECASE))
        end
      end
    end
  end
end
