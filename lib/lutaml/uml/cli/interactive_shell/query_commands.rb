# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        # QueryCommands finds and shows model elements.
        #
        # Class results are kept as qualified names, so that `show NUMBER`
        # can reopen one of them and `export last` can write them out.
        class QueryCommands < CommandBase
          # Result group -> the method that displays it
          RESULT_DISPLAY = {
            classes: :display_class_results,
            attributes: :display_attribute_results,
            associations: :display_association_results,
          }.freeze

          # Result group -> its heading
          RESULT_LABEL = {
            classes: "Class",
            attributes: "Attribute",
            associations: "Association",
          }.freeze

          def cmd_find(args)
            if args.empty?
              puts OutputFormatter.warning("Usage: find CLASS_NAME")
              return
            end

            query = args.join(" ")
            results = repository.search(query, types: [:class])[:classes]

            if results.empty?
              puts OutputFormatter.warning(
                "No classes found matching '#{query}'",
              )
            else
              puts OutputFormatter.colorize(
                "Found #{results.size} class(es):", :cyan
              )
              display_class_results(results)
            end
          end

          def cmd_show(args)
            if args.empty?
              puts OutputFormatter.warning(
                "Usage: show class QNAME | show package PATH | show NUMBER",
              )
              return
            end

            subcommand = args[0].downcase

            case subcommand
            when "class"
              show_class(args[1..].join(" "))
            when "package"
              show_package(args[1..].join(" "))
            when /\A\d+\z/
              show_numbered_result(subcommand.to_i)
            else
              show_class(args.join(" "))
            end
          end

          def cmd_search(args)
            if args.empty?
              puts OutputFormatter.warning("Usage: search QUERY")
              return
            end

            query = args.join(" ")
            results = repository.search(query)

            if results[:total].to_i.zero?
              puts OutputFormatter.warning("No results found for '#{query}'")
            else
              display_search_results(results)
            end
          end

          def cmd_results(_args)
            if last_results.nil? || last_results.empty?
              puts OutputFormatter.warning("No previous results")
            else
              puts OutputFormatter.colorize(
                "Last results (#{last_results.size}):", :cyan
              )
              last_results.each_with_index do |item, i|
                puts "  #{i + 1}. #{item}"
              end
            end
          end

          def show_class(qname)
            cls = repository.find_class(qname)

            unless cls
              puts OutputFormatter.error("Class not found: #{qname}")
              return
            end

            if config[:icons]
              puts EnhancedFormatter.format_class_details_enhanced(cls)
            else
              display_class_plain(cls, qname)
            end
          end

          def show_package(path)
            path = shell.navigation.resolve_path(path)
            pkg = repository.find_package(path)

            unless pkg
              puts OutputFormatter.error("Package not found: #{path}")
              return
            end

            display_package_contents(pkg, path)
          end

          def show_numbered_result(number)
            if last_results.nil? || last_results.empty?
              puts OutputFormatter.warning("No previous results")
              return
            end

            index = number - 1
            if index.negative? || index >= last_results.size
              puts OutputFormatter.error("Invalid result number: #{number}")
              return
            end

            show_class(last_results[index])
          end

          # Show every non-empty result group, each through the method
          # RESULT_DISPLAY names for it
          def display_search_results(results)
            RESULT_DISPLAY.each do |group, display_method|
              items = results[group]
              next if items.nil? || items.empty?

              puts ""
              puts OutputFormatter.colorize(
                "#{RESULT_LABEL[group]} Results (#{items.size}):", :cyan
              )
              public_send(display_method, items)
            end
          end

          # The three display methods below are reached by name through
          # RESULT_DISPLAY, and are therefore public.

          # List the classes a search returned, and remember their
          # qualified names as the last results
          def display_class_results(results)
            qnames = results.map(&:qualified_name)
            self.last_results = qnames
            qnames.each_with_index do |qname, i|
              puts "  #{i + 1}. #{class_icon}#{qname}"
            end
            puts ""
            puts "Use 'show NUMBER' to view details"
          end

          def display_attribute_results(items)
            items.each do |item|
              attribute = item.element
              owner = item.match_context["class_qname"] ||
                item.match_context["class_name"]
              puts "  - #{owner}::#{attribute.name} : #{attribute.type}"
            end
          end

          def display_association_results(items)
            items.each do |item|
              icon = if config[:icons]
                       "#{EnhancedFormatter::ICONS[:association]} "
                     else
                       ""
                     end
              puts "  #{icon}#{item.match_context['source']} → " \
                   "#{item.match_context['target']}"
            end
          end

          private

          def display_class_plain(cls, qname)
            puts OutputFormatter.colorize("Class: #{qname}", :cyan)
            puts ("=" * 50)
            puts ""
            puts "Name: #{cls.name}"

            display_class_attributes(cls) if displayable_attributes?(cls)
          end

          def displayable_attributes?(cls)
            cls.is_a?(Lutaml::Uml::UmlClassifier) && cls.attributes&.any?
          end

          def display_class_attributes(cls)
            puts ""
            puts OutputFormatter.colorize("Attributes:", :yellow)
            cls.attributes.each do |attr|
              puts "  - #{attr.name}: #{attr.type}"
            end
          end

          def display_package_contents(pkg, path)
            puts OutputFormatter.colorize("Package: #{path}", :cyan)
            puts ("=" * 50)
            puts ""
            puts "Name: #{pkg.name}"
            puts ""

            display_package_classes(path)
          end

          def display_package_classes(path)
            classes = repository.classes_in_package(path)
            puts OutputFormatter.colorize("Classes (#{classes.size}):",
                                          :yellow)
            classes.each do |cls|
              puts "  #{class_icon}#{cls.name}"
            end
          end

          def class_icon
            return "" unless config[:icons]

            "#{EnhancedFormatter::ICONS[:class]} "
          end
        end
      end
    end
  end
end
