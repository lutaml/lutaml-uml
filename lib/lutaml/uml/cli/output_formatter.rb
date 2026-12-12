# frozen_string_literal: true

require "json"
require "yaml"

module Lutaml
  module Uml
    class Cli
      # OutputFormatter provides formatting utilities for CLI output
      #
      # Supports multiple output formats:
      # - text: Human-readable text format
      # - table: Tabular format for structured data
      # - yaml: YAML format
      # - json: JSON format
      #
      # Results go to stdout. Progress indicators go to stderr, so that
      # `--format json` and `--format yaml` output stays parseable when it
      # is piped.
      class OutputFormatter
        # ANSI color codes for terminal output
        COLORS = {
          red: "\e[31m",
          green: "\e[32m",
          yellow: "\e[33m",
          blue: "\e[34m",
          magenta: "\e[35m",
          cyan: "\e[36m",
          reset: "\e[0m",
        }.freeze

        TABLE_COLUMN_SEPARATOR = " | "
        TABLE_HEADER_RULE = "-"
        private_constant :TABLE_COLUMN_SEPARATOR, :TABLE_HEADER_RULE

        # Format and output data based on the specified format
        #
        # @param data [Object] Data to format
        # @param format [String] Output format (text, yaml, json, table)
        # @return [String] Formatted output
        # @raise [ArgumentError] If the format is not one of the four above
        def self.format(data, format: "text")
          case format.to_s.downcase
          when "yaml"
            convert_to_plain_hash(data).to_yaml
          when "json"
            JSON.pretty_generate(convert_to_plain_hash(data))
          when "table"
            format_table(data)
          when "text"
            format_text(data)
          else
            raise ArgumentError,
                  "Unknown output format: #{format} (text|table|yaml|json)"
          end
        end

        # Convert data to a plain Ruby hash with string keys, the shape
        # both the YAML and the JSON formatters serialize.
        #
        # @param data [Object] Data to convert
        # @return [Object] Plain data
        def self.convert_to_plain_hash(data)
          case data
          when ::Hash
            data.to_h do |key, value|
              [key.to_s, convert_to_plain_hash(value)]
            end
          when ::Array
            data.map { |item| convert_to_plain_hash(item) }
          when ::String, ::Integer, ::Float, TrueClass, FalseClass, NilClass
            data
          else
            # For complex objects, keep the identifying string
            data.is_a?(Lutaml::Uml::TopElement) ? data.name : data.to_s
          end
        end

        # Format data as a table
        #
        # @param data [Hash, Array] Data to format
        # @return [String] Formatted table
        def self.format_table(data)
          return "" if data.nil? || data.empty?

          if data.is_a?(::Hash)
            format_hash_table(data)
          elsif data.is_a?(::Array) && data.first.is_a?(::Hash)
            format_array_table(data)
          elsif data.is_a?(::Array)
            format_array_table(data.map { |item| { value: item } })
          else
            data.to_s
          end
        end

        # Format a hash as a two-column table
        #
        # @param hash [Hash] Hash to format
        # @return [String] Formatted table
        def self.format_hash_table(hash)
          max_key_length = hash.keys.map { |key| key.to_s.length }.max || 0
          lines = []
          hash.each do |key, value|
            formatted_value = if value.is_a?(::Hash) || value.is_a?(::Array)
                                value.inspect
                              else
                                value.to_s
                              end
            # Kernel#format: this class has a `format` of its own
            lines << Kernel.format("%-#{max_key_length}s : %s", key,
                                   formatted_value)
          end

          lines.join("\n")
        end

        # Format an array of hashes as a table. Nothing is truncated: a
        # column is as wide as its widest cell.
        #
        # @param array [Array<Hash>] Array to format
        # @param title [String, nil] Line printed above the table
        # @return [String] Formatted table
        def self.format_array_table(array, title: nil)
          return "" if array.empty?

          headers = array.first.keys.map(&:to_s)
          rows = array.map do |record|
            headers.map { |header| table_cell(record, header) }
          end
          widths = headers.each_with_index.map do |header, index|
            [header.length, rows.map { |row| row[index].length }.max].max
          end

          lines = [title, format_table_row(headers, widths)].compact
          lines << (TABLE_HEADER_RULE * table_width(widths))
          rows.each { |row| lines << format_table_row(row, widths) }

          lines.join("\n")
        end

        # Format data as text
        #
        # @param data [Object] Data to format
        # @return [String] Formatted text
        def self.format_text(data)
          case data
          when ::Hash
            format_hash_table(data)
          when ::Array
            data.join("\n")
          else
            data.to_s
          end
        end

        # Format a tree structure with optional metadata
        #
        # @param node [Hash] Tree node with :name, :children, :classes_count,
        # :diagrams_count keys
        # @param prefix [String] Prefix for indentation
        # @param is_last [Boolean] Whether this is the last child
        # @param show_counts [Boolean] Whether to show class/diagram counts
        # @return [String] Formatted tree
        def self.format_tree( # rubocop:disable Metrics/AbcSize,Metrics/CyclomaticComplexity,Metrics/MethodLength,Metrics/PerceivedComplexity
          node, prefix: "", is_last: true, show_counts: true
        )
          return "" if node.nil?

          lines = []
          connector = is_last ? "└── " : "├── "

          # Build node display with optional counts
          node_text = node[:name]
          if show_counts
            metadata_parts = []
            if node[:classes_count]&.positive?
              metadata_parts << "#{node[:classes_count]} classes"
            end
            if node[:diagrams_count]&.positive?
              metadata_parts << "#{node[:diagrams_count]} diagrams"
            end

            unless metadata_parts.empty?
              node_text += " (#{metadata_parts.join(', ')})"
            end
          end

          lines << "#{prefix}#{connector}#{node_text}"

          children = node[:children] || []
          children.each_with_index do |child, index|
            child_is_last = (index == children.size - 1)
            extension = is_last ? "    " : "│   "
            lines << format_tree(child,
                                 prefix: prefix + extension,
                                 is_last: child_is_last,
                                 show_counts: show_counts)
          end

          lines.join("\n")
        end

        # Format statistics output
        #
        # @param stats [Hash] Statistics hash
        # @param detailed [Boolean] Whether to show detailed stats
        # @return [String] Formatted statistics
        def self.format_stats(stats, detailed: false) # rubocop:disable Metrics/AbcSize,Metrics/CyclomaticComplexity,Metrics/MethodLength,Metrics/PerceivedComplexity
          return "No statistics available" unless stats

          lines = []

          lines << colorize("Repository Statistics", :cyan)
          lines << ("=" * 50)
          lines << ""

          # Basic counts
          lines << colorize("Basic Counts:", :yellow)
          lines << "  Total Packages:    #{stats[:total_packages] || 0}"
          lines << "  Total Classes:     #{stats[:total_classes] || 0}"
          lines << "  Total Data Types:  #{stats[:total_data_types] || 0}"
          lines << "  Total Enums:       #{stats[:total_enums] || 0}"
          lines << "  Total Diagrams:    #{stats[:total_diagrams] || 0}"
          lines << ""

          # Package statistics
          lines << colorize("Package Statistics:", :yellow)
          lines << "  Max Depth:         #{stats[:max_package_depth] || 0}"
          lines << "  Avg Depth:         " \
                   "#{'%.2f' % (stats[:avg_package_depth] || 0)}"

          if detailed && stats[:packages_by_depth]
            lines << "  Depth Distribution:"
            stats[:packages_by_depth].each do |depth, count|
              lines << "    Level #{depth}: #{count} package(s)"
            end
          end
          lines << ""

          # Class statistics
          lines << colorize("Class Statistics:", :yellow)
          lines << "  Total Attributes:   #{stats[:total_attributes] || 0}"
          lines << "  Total Associations: #{stats[:total_associations] || 0}"
          lines << "  Avg Complexity:     " \
                   "#{'%.2f' % (stats[:avg_class_complexity] || 0)}"

          if detailed && stats[:classes_by_stereotype] &&
              !stats[:classes_by_stereotype].empty?
            lines << "  By Stereotype:"
            stats[:classes_by_stereotype].each do |stereotype, count|
              lines << "    #{stereotype}: #{count}"
            end
          end
          lines << ""

          # Inheritance statistics
          if stats[:total_inheritance_relationships]
            lines << colorize("Inheritance:", :yellow)
            lines << "  Relationships:     " \
                     "#{stats[:total_inheritance_relationships]}"
            lines << "  Max Depth:         #{stats[:max_inheritance_depth]}"
            lines << ""
          end

          # Quality metrics
          if detailed
            lines << colorize("Quality Metrics:", :yellow)
            lines << "  Abstract Classes:  #{stats[:abstract_class_count] || 0}"
            lines << "  Undocumented:      " \
                     "#{stats[:classes_without_documentation] || 0}"
            lines << "  Without Attrs:     " \
                     "#{stats[:classes_without_attributes] || 0}"
            lines << ""
          end

          # Most complex classes
          if detailed && stats[:most_complex_classes] &&
              !stats[:most_complex_classes].empty?
            lines << colorize("Most Complex Classes:", :yellow)
            stats[:most_complex_classes].first(5).each do |item|
              klass = item[:class]
              complexity = item[:complexity]
              class_name = klass&.name || klass.to_s

              lines << "  #{class_name} (complexity: #{complexity})"
            end
          end

          lines.join("\n")
        end

        # Colorize text for a terminal
        #
        # @param text [String] Text to colorize
        # @param color [Symbol] Color name
        # @param stream [IO] Stream the text is written to
        # @return [String] Colorized text
        def self.colorize(text, color, stream: $stdout)
          return text unless stream.tty?

          "#{COLORS[color]}#{text}#{COLORS[:reset]}"
        end

        # Format success message
        #
        # @param message [String] Message to format
        # @return [String] Formatted message
        def self.success(message)
          colorize("✓ #{message}", :green)
        end

        # Format error message
        #
        # @param message [String] Message to format
        # @return [String] Formatted message
        def self.error(message)
          colorize("✗ #{message}", :red)
        end

        # Format warning message
        #
        # @param message [String] Message to format
        # @return [String] Formatted message
        def self.warning(message)
          colorize("⚠ #{message}", :yellow)
        end

        # Show a progress indicator on stderr. The indicator stays on its
        # unfinished line until {progress_done} or {progress_abort}.
        #
        # @param message [String] Progress message
        # @return [void]
        def self.progress(message)
          @progress_pending = true
          $stderr.print colorize("⋯ #{message}...", :cyan, stream: $stderr)
          $stderr.flush
        end

        # Complete the progress indicator
        #
        # @param success [Boolean] Whether the operation succeeded
        # @return [void]
        def self.progress_done(success: true)
          @progress_pending = false
          mark = if success
                   colorize("✓", :green, stream: $stderr)
                 else
                   colorize("✗", :red, stream: $stderr)
                 end
          warn " #{mark}"
        end

        # Mark a pending progress indicator as failed; a no-op when none is
        # pending, so a command's error path can call it unconditionally.
        #
        # @return [void]
        def self.progress_abort
          progress_done(success: false) if @progress_pending
        end

        # Value of a table cell as a string
        #
        # @param record [Hash] Row data
        # @param header [String] Column header
        # @return [String]
        def self.table_cell(record, header)
          key = record.key?(header.to_sym) ? header.to_sym : header
          value = record[key]

          value.nil? ? "" : value.to_s
        end

        # One table row, every cell padded to its column width. The
        # padding of the last column is dropped: it only trails the line.
        #
        # @param cells [Array<String>] Cell values
        # @param widths [Array<Integer>] Column widths
        # @return [String]
        def self.format_table_row(cells, widths)
          cells.each_with_index
            .map { |cell, index| cell.ljust(widths[index]) }
            .join(TABLE_COLUMN_SEPARATOR)
            .rstrip
        end

        # Width of a table: every column, and every separator between them
        #
        # @param widths [Array<Integer>] Column widths
        # @return [Integer]
        def self.table_width(widths)
          widths.sum + (TABLE_COLUMN_SEPARATOR.length * (widths.size - 1))
        end

        private_class_method :table_cell, :format_table_row, :table_width
      end
    end
  end
end
