# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # StatsCommand shows repository statistics.
      class StatsCommand
        include SharedHelpers

        FORMATS = %w[text yaml json].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Display statistics about the repository.

          Examples:
            lutaml uml stats model.lur             # Repository summary
            lutaml uml stats model.lur --detailed  # Detailed breakdown
          DESC

          thor_class.option :detailed, type: :boolean, default: false,
                                       desc: "Show detailed statistics"
          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|yaml|json)"
        end

        def run(lur_path)
          guard("Stats") do
            require_format!(options[:format], FORMATS)
            repository = load_repository(lur_path)
            statistics = repository.statistics

            if options[:format] == "text"
              puts OutputFormatter.format_stats(statistics,
                                                detailed: options[:detailed])
            else
              puts OutputFormatter.format(statistics,
                                          format: options[:format])
            end
          end
        end
      end
    end
  end
end
