# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # EnhancedFormatter provides the formatting the interactive shell
      # adds on top of OutputFormatter: Unicode icons, tree views with
      # icons, and visual class and statistics views.
      class EnhancedFormatter < OutputFormatter
        # Unicode icons for different element types
        ICONS = {
          package: "📦",
          class: "📋",
          enum: "🔢",
          datatype: "📊",
          diagram: "🖼️",
          favorite: "⭐",
          attribute: "🔹",
          operation: "⚙️",
          association: "🔗",
        }.freeze

        # Tree drawing characters
        TREE_CHARS = {
          vertical: "│",
          horizontal: "─",
          branch: "├",
          corner: "└",
        }.freeze

        # Format a tree structure with icons and counts
        #
        # @param node [Hash] Tree node with :name, :children,
        # :classes_count and :diagrams_count keys
        # @param config [Hash] Configuration options
        # @option config [Boolean] :show_counts Display class and diagram
        #   counts
        # @param prefix [String] Current indentation prefix
        # @param is_last [Boolean] Whether this is the last sibling
        # @return [String] Formatted tree with icons
        def self.format_tree_with_icons( # rubocop:disable Metrics/AbcSize,Metrics/CyclomaticComplexity,Metrics/MethodLength,Metrics/PerceivedComplexity
          node, config = {}, prefix: "", is_last: true
        )
          return "" if node.nil?

          config = { show_counts: true }.merge(config)

          lines = []
          connector = if is_last
                        "#{TREE_CHARS[:corner]}#{TREE_CHARS[:horizontal]}" \
                          "#{TREE_CHARS[:horizontal]} "
                      else
                        "#{TREE_CHARS[:branch]}#{TREE_CHARS[:horizontal]}" \
                          "#{TREE_CHARS[:horizontal]} "
                      end

          node_text = "#{ICONS[:package]} #{node[:name] || 'unknown'}"
          node_text += build_metadata_string(node, config)
          lines << "#{prefix}#{connector}#{node_text}"

          # Process children
          children = node[:children] || []
          children.each_with_index do |child, index|
            child_is_last = (index == children.size - 1)
            extension = is_last ? "    " : "#{TREE_CHARS[:vertical]}   "
            lines << format_tree_with_icons(
              child,
              config,
              prefix: prefix + extension,
              is_last: child_is_last,
            )
          end

          lines.join("\n")
        end

        # Format class details with enhanced visual formatting
        #
        # @param klass [Object] Class object to display
        # @return [String] Enhanced class details
        def self.format_class_details_enhanced(klass) # rubocop:disable Metrics/AbcSize,Metrics/CyclomaticComplexity,Metrics/MethodLength,Metrics/PerceivedComplexity
          lines = []

          # Header box
          lines << "╔#{'═' * 78}╗"
          class_name = "#{ICONS[:class]} #{klass.name}"
          lines << "║ #{class_name.ljust(76)} ║"
          lines << "╚#{'═' * 78}╝"
          lines << ""

          # Basic information
          lines << colorize("Basic Information:", :cyan)
          if klass.is_a?(Lutaml::Uml::TopElement) && klass.xmi_id
            lines << "  XMI ID:      #{klass.xmi_id}"
          end
          if klass.is_a?(Lutaml::Uml::TopElement) && klass.stereotype&.any?
            lines << "  Stereotype:  #{klass.stereotype.join(', ')}"
          end
          if klass.is_a?(Lutaml::Uml::UmlClassifier)
            lines << "  Abstract:    #{klass.is_abstract ? 'Yes' : 'No'}"
          end
          lines << ""

          # Attributes
          if klass.is_a?(Lutaml::Uml::UmlClassifier) && klass.attributes&.any?
            lines << colorize(
              "#{ICONS[:attribute]} Attributes (#{klass.attributes.size}):",
              :yellow,
            )
            attr_data = klass.attributes.map do |attr|
              {
                name: attr.name,
                type: attr.type || "Unknown",
                cardinality: format_cardinality(attr),
              }
            end
            lines << indent_text(format_array_table(attr_data), 2)
            lines << ""
          end

          # Operations
          if klass.is_a?(Lutaml::Uml::UmlClassifier) && klass.operations&.any?
            lines << colorize(
              "#{ICONS[:operation]} Operations (#{klass.operations.size}):",
              :yellow,
            )
            klass.operations.each do |op|
              params = op.owned_parameter
                .map { |p| "#{p.name}: #{p.type}" }
                .join(", ")
              return_type = op.return_type ? " : #{op.return_type}" : ""
              lines << "  #{ICONS[:operation]} #{op.name}(#{params})" \
                       "#{return_type}"
            end
            lines << ""
          end

          lines.join("\n")
        end

        # Format statistics with visual enhancements
        #
        # @param stats [Hash] Statistics data
        # @return [String] Formatted statistics
        def self.format_stats_enhanced(stats) # rubocop:disable Metrics/AbcSize,Metrics/CyclomaticComplexity,Metrics/MethodLength,Metrics/PerceivedComplexity
          lines = []

          # Header
          header = "Repository Statistics"
          padding = (78 - header.length) / 2
          lines << colorize("╔#{'═' * 78}╗", :cyan)
          trailing = " " * (78 - padding - header.length)
          lines << colorize("║#{' ' * padding}#{header}#{trailing}║", :cyan)
          lines << colorize("╚#{'═' * 78}╝", :cyan)
          lines << ""

          # Package stats
          lines << colorize("#{ICONS[:package]} Packages", :yellow)
          lines << "  Total:        #{stats[:total_packages]}"
          lines << "  Max Depth:    #{stats[:max_package_depth]}"
          lines << "  Avg Depth:    #{'%.2f' % stats[:avg_package_depth]}"
          lines << ""

          # Class stats
          lines << colorize("#{ICONS[:class]} Classes", :yellow)
          lines << "  Total:        #{stats[:total_classes]}"
          lines << "  Data Types:   #{stats[:total_data_types]}"
          lines << "  Enumerations: #{stats[:total_enums]}"
          lines << "  Attributes:   #{stats[:total_attributes]}"
          lines << ""

          # Relationships
          lines << colorize("#{ICONS[:association]} Relationships", :yellow)
          lines << "  Associations: #{stats[:total_associations]}"
          if stats[:total_inheritance_relationships]
            relationships = stats[:total_inheritance_relationships]
            lines << "  Inheritance:  #{relationships}"
            lines << "  Max Depth:    #{stats[:max_inheritance_depth]}"
          end
          lines << ""

          # Diagrams
          if stats[:total_diagrams]&.positive?
            lines << colorize("#{ICONS[:diagram]} Diagrams", :yellow)
            lines << "  Total:        #{stats[:total_diagrams]}"
            lines << ""
          end

          lines.join("\n")
        end

        # Build the class and diagram counts shown after a tree node name
        #
        # @param node [Hash] Tree node
        # @param config [Hash] Display configuration
        # @return [String] Formatted metadata
        def self.build_metadata_string(node, config)
          return "" unless config[:show_counts]

          metadata_parts = []
          if node[:classes_count]&.positive?
            metadata_parts << "#{node[:classes_count]} classes"
          end
          if node[:diagrams_count]&.positive?
            metadata_parts << "#{node[:diagrams_count]} diagrams"
          end
          return "" if metadata_parts.empty?

          " (#{metadata_parts.join(', ')})"
        end

        # Indent text by a number of spaces
        #
        # @param text [String] Text to indent
        # @param spaces [Integer] Number of spaces
        # @return [String] Indented text
        def self.indent_text(text, spaces)
          indent = " " * spaces
          text.split("\n").map { |line| "#{indent}#{line}" }.join("\n")
        end

        # Format cardinality for display
        #
        # @param attr [Object] Attribute with cardinality
        # @return [String] Formatted cardinality
        def self.format_cardinality(attr)
          return "" unless attr.cardinality

          card = attr.cardinality
          min = card.min || "0"
          max = card.max || "*"
          "[#{min}..#{max}]"
        end
      end
    end
  end
end
