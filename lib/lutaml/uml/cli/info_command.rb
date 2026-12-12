# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # InfoCommand displays package metadata.
      class InfoCommand
        include SharedHelpers

        FORMATS = %w[text yaml json].freeze

        # Metadata fields shown in the text view, with their label
        INFO_FIELDS = {
          "Name:" => :name,
          "Version:" => :version,
          "Publisher:" => :publisher,
          "License:" => :license,
          "Description:" => :description,
          "Keywords:" => :keywords,
          "Homepage:" => :homepage,
          "Maintainers:" => :maintainers,
          "Format:" => :serialization_format,
        }.freeze

        # Model counts shown in the text view, with their label
        CONTENT_FIELDS = {
          "Packages:" => :total_packages,
          "Classes:" => :total_classes,
          "Data Types:" => :total_data_types,
          "Enumerations:" => :total_enums,
          "Diagrams:" => :total_diagrams,
        }.freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Display the metadata and the statistics of a LUR package.

          Example:
            lutaml uml info model.lur

            lutaml uml info model.lur --format json
          DESC

          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|yaml|json)"
        end

        def run(lur_path)
          guard("Info") do
            require_format!(options[:format], FORMATS)
            repository = load_repository(lur_path)
            metadata = package_metadata(repository)

            if options[:format] == "text"
              puts text_report(metadata, repository.statistics)
            else
              puts OutputFormatter.format(report(metadata, repository),
                                          format: options[:format])
            end
          end
        end

        private

        def package_metadata(repository)
          metadata = repository.metadata
          unless metadata
            raise Thor::Error, "Invalid package: missing metadata"
          end

          metadata
        end

        # The whole report: package metadata and statistics
        def report(metadata, repository)
          {
            "metadata" => metadata.to_hash,
            "statistics" => repository.statistics,
          }
        end

        def text_report(metadata, statistics)
          lines = []
          lines << OutputFormatter.colorize("Package Information", :cyan)
          lines << ("=" * 50)
          lines << ""
          lines.concat(metadata_lines(metadata))
          lines << ""
          lines << OutputFormatter.colorize("Contents:", :yellow)
          CONTENT_FIELDS.each do |label, key|
            lines << "  #{label.ljust(15)} #{statistics[key]}"
          end
          lines.join("\n")
        end

        def metadata_lines(metadata)
          lines = INFO_FIELDS.filter_map do |label, attribute|
            value = metadata.public_send(attribute)
            "#{label.ljust(14)} #{value}" if value
          end
          if metadata.authors&.any?
            lines << "#{'Authors:'.ljust(14)} #{metadata.authors.join(', ')}"
          end
          lines
        end
      end
    end
  end
end
