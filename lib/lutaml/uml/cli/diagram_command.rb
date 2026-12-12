# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # DiagramCommand lists the diagrams of a repository.
      #
      # Rendering EA diagrams to SVG lives in the companion `ea` gem (the
      # `ea` executable), which owns the diagram rendering infrastructure.
      class DiagramCommand
        include SharedHelpers

        ACTIONS = %w[list].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Diagram commands.

          The only action is `list`:
            lutaml uml diagram list model.lur

          Rendering EA diagrams to SVG lives in the ea gem.
          DESC
        end

        def run(action, lur_path = nil)
          guard("Diagram") do
            unless ACTIONS.include?(action)
              raise Thor::Error, "Unknown action: #{action}. " \
                                 "Available actions: #{ACTIONS.join(', ')}"
            end
            unless lur_path
              raise Thor::Error, "Usage: lutaml uml diagram #{action} LUR"
            end

            list_diagrams(load_repository(lur_path))
          end
        end

        private

        def list_diagrams(repository)
          diagrams = repository.all_diagrams
          if diagrams.empty?
            puts "No diagrams found in the repository."
            return
          end

          puts "Diagrams found: #{diagrams.size}"
          puts ("=" * 50)
          diagrams.each_with_index do |diagram, index|
            print_diagram_entry(diagram, index)
          end
          puts ("=" * 50)
          puts "Total: #{diagrams.size} diagrams"
        end

        def print_diagram_entry(diagram, index)
          puts ""
          puts "[#{index + 1}] #{diagram.name}"
          puts "  Type: #{diagram.diagram_type}"
          puts "  XMI ID: #{diagram.xmi_id}"
          puts "  Package: #{diagram.package_name || 'Unknown'}"
          if diagram.diagram_objects&.any?
            puts "  Objects: #{diagram.diagram_objects.size}"
          end
          return unless diagram.diagram_links&.any?

          puts "  Links: #{diagram.diagram_links.size}"
        end
      end
    end
  end
end
