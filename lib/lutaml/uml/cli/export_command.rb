# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # ExportCommand exports repository data to structured formats.
      class ExportCommand
        include SharedHelpers

        # Export format -> exporter class name under
        # Lutaml::UmlRepository::Exporters. Adding a format is a one-line
        # entry here; the exporter is loaded only when it is requested.
        EXPORTERS = {
          "json" => :JsonExporter,
          "markdown" => :MarkdownExporter,
        }.freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Export repository data to various formats.

          Examples:
            lutaml uml export model.lur --format json -o model.json
            lutaml uml export model.lur --format markdown -o docs/
            lutaml uml export model.lur --format json -o core.json \
              --package ModelRoot::Core
          DESC

          thor_class.option :format, type: :string, required: true,
                                     desc: "Export format (json|markdown)"
          thor_class.option :output, aliases: "-o", required: true,
                                     desc: "Output path"
          thor_class.option :package, type: :string,
                                      desc: "Restrict to this package path"
          thor_class.option :recursive, type: :boolean, default: true,
                                        desc: "Include nested packages"
        end

        def run(lur_path)
          guard("Export") do
            format = options[:format].downcase
            exporter_class = exporter_class_for(format)
            repository = load_repository(lur_path)

            OutputFormatter.progress("Exporting to #{format}")
            exporter_class.new(repository).export(options[:output],
                                                  export_options)
            OutputFormatter.progress_done
            puts OutputFormatter.success("Exported to #{options[:output]}")
          end
        end

        private

        def exporter_class_for(format)
          exporter_name = EXPORTERS[format]
          unless exporter_name
            raise Thor::Error, "Unknown export format: #{options[:format]} " \
                               "(#{EXPORTERS.keys.join('|')})"
          end

          Lutaml::UmlRepository::Exporters.const_get(exporter_name)
        end

        def export_options
          { recursive: options[:recursive] }.tap do |export|
            export[:package] = options[:package] if options[:package]
          end
        end
      end
    end
  end
end
