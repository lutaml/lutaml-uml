# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # ValidateCommand validates LUR packages.
      class ValidateCommand
        include SharedHelpers

        FORMATS = %w[text json].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Validate a LUR package for consistency and completeness.

          The checks cover dangling type references, generalization
          references, circular inheritance, association references, and
          multiplicities.

          Examples:
            lutaml uml validate model.lur
            lutaml uml validate model.lur --strict
            lutaml uml validate model.lur --verbose
            lutaml uml validate model.lur --format json -o report.json
          DESC

          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|json)"
          thor_class.option :output, aliases: "-o", type: :string,
                                     desc: "Save report to file"
          thor_class.option :strict, type: :boolean, default: false,
                                     desc: "Exit with an error if validation " \
                                           "fails"
          thor_class.option :show_warnings, type: :boolean, default: true,
                                            desc: "Show warnings in output"
          thor_class.option :verbose, type: :boolean, default: false,
                                      desc: "Show the type resolution of " \
                                            "every attribute"
        end

        def run(lur_path)
          guard("Validation") do
            require_format!(options[:format], FORMATS)
            result = validate(lur_path)
            deliver(build_report(result))
            if options[:strict] && !result.valid?
              raise Thor::Error, "Package validation failed"
            end
          end
        end

        private

        def validate(lur_path)
          repository = load_repository(lur_path)
          OutputFormatter.progress("Validating repository")
          result = repository.validate(verbose: options[:verbose])
          OutputFormatter.progress_done
          result
        end

        def build_report(result)
          if options[:format] == "json"
            OutputFormatter.format(json_report(result), format: "json")
          else
            text_report(result)
          end
        end

        # The whole report as plain data
        def json_report(result)
          report = {
            "valid" => result.valid?,
            "summary" => result.summary,
            "errors" => result.errors,
            "external_references" => result.external_references,
          }
          report["warnings"] = result.warnings if options[:show_warnings]
          if options[:verbose] && result.validation_details
            report["validation_details"] = result.validation_details
          end
          report
        end

        def text_report(result) # rubocop:disable Metrics/AbcSize,Metrics/MethodLength
          lines = []
          lines << ""
          lines << if result.valid?
                     OutputFormatter.success("Package is valid")
                   else
                     OutputFormatter.warning("Package has validation issues")
                   end
          lines << result.summary

          if options[:show_warnings] && result.warnings.any?
            lines << ""
            lines << OutputFormatter.colorize("Warnings:", :yellow)
            result.warnings.each { |w| lines << "  - #{w}" }
          end

          if result.errors.any?
            lines << ""
            lines << OutputFormatter.colorize("Errors:", :red)
            result.errors.each { |e| lines << "  - #{e}" }
          end

          if result.has_external_references?
            lines.concat(external_reference_lines(result))
          end

          if options[:verbose] && result.validation_details
            lines.concat(validation_detail_lines(result.validation_details))
          end
          lines.join("\n")
        end

        def external_reference_lines(result)
          references = result.external_references
          lines = []
          lines << ""
          lines << OutputFormatter.colorize(
            "External Type References (#{references.size}):", :cyan
          )
          lines << ""
          lines << OutputFormatter.format_array_table(
            references,
            title: "Types referenced but not defined in this repository",
          )
          lines
        end

        def validation_detail_lines(details)
          lines = []
          lines << ""
          lines << OutputFormatter.colorize("Detailed Type Validation:", :cyan)
          lines << ""
          details.each do |detail|
            lines << OutputFormatter.colorize("Class: #{detail[:class_name]}",
                                              :cyan)
            detail[:attributes].each { |attr| lines.concat(detail_lines(attr)) }
            lines << ""
          end
          lines
        end

        def detail_lines(attr_detail)
          symbol = if attr_detail[:valid]
                     OutputFormatter.colorize("✓", :green)
                   else
                     OutputFormatter.colorize("✗", :red)
                   end
          lines = ["  #{symbol} #{attr_detail[:attribute_name]}: " \
                   "#{attr_detail[:type_value]}"]
          if attr_detail[:resolved_to]
            lines << "      → #{attr_detail[:resolved_to]}"
          elsif !attr_detail[:valid]
            lines << "      → (not found)"
          end
          lines
        end

        def deliver(report)
          if options[:output]
            File.write(options[:output], "#{report}\n")
            puts OutputFormatter.success(
              "Validation report saved to: #{options[:output]}",
            )
          else
            puts report
          end
        end
      end
    end
  end
end
