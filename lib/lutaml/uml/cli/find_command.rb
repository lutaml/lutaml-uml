# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # FindCommand finds elements by criteria.
      #
      # The first criterion given wins: --pattern, then --stereotype, then
      # --package. Results are the qualified names of the matching classes.
      class FindCommand
        include SharedHelpers

        FORMATS = %w[text yaml json].freeze

        FILTERS = %i[pattern stereotype package].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Find classes matching specific criteria.

          Examples:
            lutaml uml find model.lur --stereotype entity
            lutaml uml find model.lur --package ModelRoot::Core
            lutaml uml find model.lur --pattern "^Building.*"
          DESC

          thor_class.option :stereotype, type: :string,
                                         desc: "Filter by stereotype"
          thor_class.option :package, type: :string, desc: "Filter by package"
          thor_class.option :pattern, type: :string,
                                      desc: "Match the class name pattern " \
                                            "(regular expression)"
          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|yaml|json)"
        end

        def run(lur_path)
          guard("Find") do
            require_filter!
            require_format!(options[:format], FORMATS)
            repository = load_repository(lur_path)
            names = find_elements(repository)

            if names.empty?
              puts "No elements found matching #{filter_description}"
            else
              puts OutputFormatter.format(names, format: options[:format])
            end
          end
        end

        private

        def require_filter!
          return if FILTERS.any? { |filter| options[filter] }

          raise Thor::Error, "Please specify at least one filter: " \
                             "--pattern, --stereotype, or --package"
        end

        def find_elements(repository)
          classes =
            if options[:pattern]
              repository.search(options[:pattern], types: [:class])[:classes]
                .map(&:qualified_name)
            elsif options[:stereotype]
              qualified_names(repository,
                              repository.find_classes_by_stereotype(
                                options[:stereotype],
                              ))
            else
              qualified_names(
                repository,
                repository.classes_in_package(options[:package],
                                              recursive: false),
              )
            end
          classes.compact
        end

        def qualified_names(repository, classes)
          classes.map { |klass| repository.qualified_name_for(klass) }
        end

        def filter_description
          filter = FILTERS.find { |candidate| options[candidate] }
          "#{filter}: #{options[filter]}"
        end
      end
    end
  end
end
