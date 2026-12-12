# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        # NavigationCommands moves the shell through the package hierarchy.
        class NavigationCommands < CommandBase
          def cmd_cd(args)
            if args.empty?
              puts OutputFormatter.warning("Usage: cd PATH")
              return
            end

            path = resolve_path(args[0])
            if repository.find_package(path)
              push_path_history
              self.current_path = path
              puts "Changed to: #{path}"
            else
              puts OutputFormatter.error("Package not found: #{path}")
            end
          end

          def cmd_pwd(_args)
            puts current_path
          end

          def cmd_ls(args)
            path = args.empty? ? current_path : resolve_path(args[0])
            recursive = args.include?("-r") || args.include?("--recursive")

            packages = repository.list_packages(path, recursive: recursive)

            if packages.empty?
              puts OutputFormatter.warning("No packages found at #{path}")
            else
              display_packages(packages)
            end
          end

          def cmd_tree(args)
            path = args.empty? ? current_path : resolve_path(args[0])

            tree_data = repository.package_tree(path,
                                                max_depth: extract_depth(args))

            unless tree_data
              puts OutputFormatter.error("Package not found: #{path}")
              return
            end

            puts format_tree(tree_data)
          end

          def cmd_up(_args)
            if current_path == InteractiveShell::ROOT_PATH
              puts OutputFormatter.warning("Already at root")
              return
            end

            parts = current_path.split("::")
            parts.pop
            new_path = if parts.empty?
                         InteractiveShell::ROOT_PATH
                       else
                         parts.join("::")
                       end

            push_path_history
            self.current_path = new_path
            puts "Changed to: #{current_path}"
          end

          def cmd_root(_args)
            if current_path == InteractiveShell::ROOT_PATH
              puts "Already at root"
            else
              push_path_history
              self.current_path = InteractiveShell::ROOT_PATH
              puts "Changed to: #{InteractiveShell::ROOT_PATH}"
            end
          end

          # Return to the location left by the last move. The history holds
          # the locations left behind, newest last.
          def cmd_back(_args)
            if path_history.empty?
              puts OutputFormatter.warning("No previous location")
            else
              self.current_path = path_history.pop
              puts "Changed to: #{current_path}"
            end
          end

          # The package path a user-typed path refers to, relative to the
          # current location
          #
          # @param path [String] User-typed path
          # @return [String] Absolute package path
          def resolve_path(path)
            return path if path.start_with?(InteractiveShell::ROOT_PATH)
            return current_path if path == "."
            return InteractiveShell::ROOT_PATH if path == "/"
            return resolve_parent_path(path) if path.start_with?("../")
            return resolve_child_path(path) if path.start_with?("./")

            resolve_simple_path(path)
          end

          private

          def display_packages(packages)
            packages.each do |pkg|
              icon = if config[:icons]
                       "#{EnhancedFormatter::ICONS[:package]} "
                     else
                       ""
                     end
              puts "#{icon}#{pkg.name}"
            end
            puts ""
            puts "Total: #{packages.size} package(s)"
          end

          def extract_depth(args)
            args.each_with_index do |arg, i|
              return args[i + 1].to_i if arg == "-d" && args[i + 1]
            end
            nil
          end

          def format_tree(tree_data)
            if config[:icons]
              EnhancedFormatter.format_tree_with_icons(tree_data, config)
            else
              OutputFormatter.format_tree(tree_data)
            end
          end

          def resolve_child_path(path)
            "#{current_path}::#{path[2..]}"
          end

          # The current location is always an absolute package path, of
          # which ModelRoot is the top, so a bare name is appended to it.
          def resolve_simple_path(path)
            "#{current_path}::#{path}"
          end

          def resolve_parent_path(path)
            parts = current_path.split("::")
            path.scan("../").each { parts.pop }
            remaining = path.gsub(/^(\.\.\/)+/, "")
            new_path = parts + remaining.split("/")
            new_path.join("::")
          end

          def push_path_history
            return if path_history.last == current_path

            path_history << current_path
          end
        end
      end
    end
  end
end
