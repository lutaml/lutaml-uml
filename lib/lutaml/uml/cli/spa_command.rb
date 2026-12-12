# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # SpaCommand generates the static SPA browser for a UML model.
      #
      # The output is one self-contained HTML file: the pre-built frontend
      # and the model data are embedded in it, so it opens directly in a
      # browser.
      class SpaCommand
        include SharedHelpers

        OUTPUT_MODE = :single_file

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Generate a single-page application (SPA) for browsing a UML model.

          The output is one self-contained HTML file; open it in a browser
          to browse the model.

          Examples:
            lutaml uml build-spa model.lur -o browser.html

            lutaml uml build-spa model.lur -o browser.html --title "My Model"

            lutaml uml build-spa model.lur -o browser.html --config config.yml
          DESC

          thor_class.option :output, aliases: "-o", required: true,
                                     desc: "Output HTML file path"
          thor_class.option :title, type: :string,
                                    desc: "Site title (default: the title " \
                                          "from the configuration)"
          thor_class.option :config, type: :string,
                                     desc: "Path to a YAML configuration " \
                                           "file (metadata, appearance, etc.)"
        end

        def run(lur_path)
          guard("SPA generation") do
            configuration = build_configuration
            output_path = resolve_output_path(options[:output])
            repository = load_repository(lur_path)

            OutputFormatter.progress("Generating SPA")
            Lutaml::UmlRepository::StaticSite.generate(
              repository,
              mode: OUTPUT_MODE,
              output: output_path,
              config: configuration,
            )
            OutputFormatter.progress_done

            display_success_message(output_path)
          end
        end

        private

        def build_configuration
          if options[:config] && !File.exist?(options[:config])
            raise Thor::Error,
                  "Configuration file not found: #{options[:config]}"
          end

          configuration = Lutaml::UmlRepository::StaticSite.configuration(
            options[:config],
          )
          if options[:title]
            configuration.ui ||= ui_config_class.new
            configuration.ui.title = options[:title]
          end
          configuration
        end

        def ui_config_class
          Lutaml::UmlRepository::StaticSite::Configuration::UIConfig
        end

        # Single-file output is an HTML file; the extension is added when
        # the given path has none.
        def resolve_output_path(output)
          File.extname(output).empty? ? "#{output}.html" : output
        end

        def display_success_message(output_path)
          size_mb = File.size(output_path) / 1024.0 / 1024.0
          puts ""
          puts OutputFormatter.success(
            "Generated single-file SPA: #{output_path} " \
            "(#{'%.2f' % size_mb} MB)",
          )
          puts OutputFormatter.colorize("Open in browser to view", :cyan)
        end
      end
    end
  end
end
