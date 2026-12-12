# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # TreeCommand shows hierarchical tree view.
      class TreeCommand
        include SharedHelpers

        FORMATS = %w[text yaml json].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Display a tree view of the package hierarchy.

          Examples:
            lutaml uml tree model.lur                     # Full tree
            lutaml uml tree model.lur ModelRoot::Core     # Subtree
            lutaml uml tree model.lur --depth 2           # Limited depth
          DESC

          thor_class.option :depth, aliases: "-d", type: :numeric,
                                    desc: "Maximum depth to display"
          thor_class.option :show_counts, type: :boolean, default: true,
                                          desc: "Show class and diagram counts"
          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|yaml|json)"
        end

        def run(lur_path, path = nil)
          guard("Tree") do
            require_format!(options[:format], FORMATS)
            package_path = normalize_path(path)
            repository = load_repository(lur_path)
            tree_data = repository.package_tree(package_path,
                                                max_depth: options[:depth])
            unless tree_data
              raise Thor::Error, "Package not found: #{package_path}"
            end

            puts render(tree_data)
          end
        end

        private

        def render(tree_data)
          if options[:format] == "text"
            display_tree_without_root(tree_data,
                                      show_counts: options[:show_counts])
          else
            OutputFormatter.format(tree_data, format: options[:format])
          end
        end

        # The ModelRoot node itself is not drawn: its children are the
        # top-level packages the user asked to see.
        def display_tree_without_root(tree_data, show_counts: true)
          unless root?(tree_data)
            return OutputFormatter.format_tree(tree_data,
                                               show_counts: show_counts)
          end

          children = tree_data[:children]
          return "(empty repository)" if children.empty?

          children.map do |child|
            OutputFormatter.format_tree(child, show_counts: show_counts)
          end.join("\n")
        end

        def root?(tree_data)
          tree_data.is_a?(::Hash) && tree_data[:name] == "ModelRoot"
        end
      end
    end
  end
end
