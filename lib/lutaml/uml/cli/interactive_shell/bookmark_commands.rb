# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        # BookmarkCommands keeps named places of the model and returns to
        # them.
        #
        # A bookmark target is either the package path the shell was in, or
        # the first of the last results (a class qualified name).
        class BookmarkCommands < CommandBase
          def cmd_bookmark(args)
            return bookmark_list if args.empty?

            subcommand = args[0].downcase

            case subcommand
            when "add"
              bookmark_add(args[1])
            when "list"
              bookmark_list
            when "go"
              bookmark_go(args[1])
            when "rm", "remove"
              bookmark_remove(args[1])
            else
              bookmark_go(subcommand)
            end
          end

          def bookmark_add(name)
            if name.nil? || name.empty?
              puts OutputFormatter.warning("Usage: bookmark add NAME")
              return
            end

            target = last_results&.first || current_path
            bookmarks[name] = target
            puts OutputFormatter.success("Bookmark '#{name}' added: #{target}")
          end

          def bookmark_list
            if bookmarks.empty?
              puts "No bookmarks"
            else
              puts OutputFormatter.colorize("Bookmarks:", :cyan)
              bookmarks.each do |name, target|
                icon = if config[:icons]
                         "#{EnhancedFormatter::ICONS[:favorite]} "
                       else
                         ""
                       end
                puts "  #{icon}#{name} → #{target}"
              end
            end
          end

          # Go to a bookmark: move into a package target, or show a class
          # target.
          def bookmark_go(name)
            unless bookmarks.key?(name)
              puts OutputFormatter.error("Bookmark not found: #{name}")
              return
            end

            target = bookmarks[name]
            if repository.find_package(target)
              push_path_history
              self.current_path = target
              puts "Changed to: #{target}"
            elsif repository.find_class(target)
              shell.query.show_class(target)
            else
              puts OutputFormatter.warning(
                "Bookmark target no longer exists: #{target}",
              )
            end
          end

          def bookmark_remove(name)
            if bookmarks.delete(name)
              puts OutputFormatter.success("Bookmark '#{name}' removed")
            else
              puts OutputFormatter.error("Bookmark not found: #{name}")
            end
          end

          private

          def push_path_history
            return if path_history.last == current_path

            path_history << current_path
          end
        end
      end
    end
  end
end
