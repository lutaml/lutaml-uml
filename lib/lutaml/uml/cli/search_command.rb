# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # SearchCommand performs full-text search in model.
      class SearchCommand
        include SharedHelpers

        # Result groups, in the order they are displayed
        RESULT_GROUPS = %i[classes attributes associations].freeze

        # Element types the repository search accepts
        SEARCH_TYPES = %w[class attribute association].freeze

        # Fields the repository search reads
        SEARCH_FIELDS = %w[name documentation].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Perform full-text search across model elements.

          Examples:
            lutaml uml search model.lur "building"
            lutaml uml search model.lur "building" --type class
            lutaml uml search model.lur "urban" --in name documentation
            lutaml uml search model.lur "core" --package ModelRoot::Core
          DESC

          thor_class.option :type, type: :array,
                                   default: SEARCH_TYPES,
                                   desc: "Types to search " \
                                         "(class|attribute|association)"
          thor_class.option :package, type: :string,
                                      desc: "Only results inside this " \
                                            "package path"
          thor_class.option :in, type: :array, default: ["name"],
                                 desc: "Search in fields (name, documentation)"
          thor_class.option :format, type: :string, default: "table",
                                     desc: "Output format " \
                                           "(text|table|yaml|json)"
          thor_class.option :limit, type: :numeric,
                                    desc: "Maximum number of results"
        end

        def run(lur_path, query)
          guard("Search") do
            repository = load_repository(lur_path)
            results = repository.search(
              query,
              types: resolve_list(options[:type], SEARCH_TYPES, "type"),
              fields: resolve_list(options[:in], SEARCH_FIELDS, "field"),
            )
            display(collect_results(results), query)
          end
        end

        private

        # Every result of every group, narrowed by --package and --limit
        def collect_results(results)
          collected = RESULT_GROUPS.flat_map { |group| results[group] || [] }
          if options[:package]
            collected = collected.select do |result|
              result.package_path.to_s.start_with?(options[:package])
            end
          end
          collected = collected.first(options[:limit]) if options[:limit]
          collected
        end

        def display(results, query)
          if results.empty?
            puts OutputFormatter.warning("No results found for '#{query}'")
          elsif options[:format] == "table"
            puts OutputFormatter.format_array_table(
              results.map do |result|
                {
                  type: result.element_type,
                  name: result.qualified_name,
                  package: result.package_path,
                }
              end,
            )
          elsif options[:format] == "text"
            puts(results.map { |result| text_line(result) })
          else
            puts OutputFormatter.format(results.map(&:to_hash),
                                        format: options[:format])
          end
        end

        def text_line(result)
          "#{result.element_type.ljust(12)} #{result.qualified_name} " \
            "(#{result.package_path})"
        end

        # A comma-separated or repeated option value as a list of values
        def resolve_list(value, allowed, label)
          list = Array(value).flat_map { |item| item.to_s.split(",") }
            .map(&:strip)
          unknown = list - allowed
          unless unknown.empty?
            raise Thor::Error, "Unknown search #{label}: " \
                               "#{unknown.join(', ')} " \
                               "(#{allowed.join('|')})"
          end
          list.map(&:to_sym)
        end
      end
    end
  end
end
