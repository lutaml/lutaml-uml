# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # InteractiveShell is the interactive shell behind `lutaml uml repl`.
      #
      # It holds the loaded repository, the current package path, the
      # navigation history and the bookmarks, and hands each input line to
      # the command object that owns that command.
      class InteractiveShell
        autoload :BookmarkCommands,
                 "lutaml/uml/cli/interactive_shell/bookmark_commands"
        autoload :CommandBase,
                 "lutaml/uml/cli/interactive_shell/command_base"
        autoload :ExportHandler,
                 "lutaml/uml/cli/interactive_shell/export_handler"
        autoload :HelpDisplay,
                 "lutaml/uml/cli/interactive_shell/help_display"
        autoload :LineEditor,
                 "lutaml/uml/cli/interactive_shell/line_editor"
        autoload :NavigationCommands,
                 "lutaml/uml/cli/interactive_shell/navigation_commands"
        autoload :QueryCommands,
                 "lutaml/uml/cli/interactive_shell/query_commands"

        HISTORY_FILE = File.expand_path("~/.lutaml-uml-history")
        MAX_HISTORY = 1000
        ROOT_PATH = "ModelRoot"

        EXIT_COMMANDS = %w[exit quit q].freeze

        # Every word the shell accepts, for tab completion
        COMMANDS = %w[
          cd pwd ls list tree up root back
          find f show s search ? results
          bookmark bm
          export
          help h history clear cls config stats
          exit quit q
        ].freeze

        # Input word -> the command object that owns it
        COMMAND_DISPATCH = {
          # Navigation
          "cd" => :navigation, "pwd" => :navigation,
          "ls" => :navigation, "list" => :navigation,
          "tree" => :navigation, "up" => :navigation,
          "root" => :navigation, "back" => :navigation,
          # Query
          "find" => :query, "f" => :query,
          "show" => :query, "s" => :query,
          "search" => :query, "?" => :query,
          "results" => :query,
          # Bookmarks
          "bookmark" => :bookmarks_cmd, "bm" => :bookmarks_cmd,
          # Export
          "export" => :export,
          # Utilities
          "help" => :help, "h" => :help,
          "history" => :help,
          "clear" => :help, "cls" => :help,
          "config" => :help,
          "stats" => :help
        }.freeze

        # Input word -> the method of the owning command object
        METHOD_MAP = {
          "cd" => :cmd_cd, "pwd" => :cmd_pwd,
          "ls" => :cmd_ls, "list" => :cmd_ls,
          "tree" => :cmd_tree, "up" => :cmd_up,
          "root" => :cmd_root, "back" => :cmd_back,
          "find" => :cmd_find, "f" => :cmd_find,
          "show" => :cmd_show, "s" => :cmd_show,
          "search" => :cmd_search, "?" => :cmd_search,
          "results" => :cmd_results,
          "bookmark" => :cmd_bookmark, "bm" => :cmd_bookmark,
          "export" => :cmd_export,
          "help" => :cmd_help, "h" => :cmd_help,
          "history" => :cmd_history,
          "clear" => :cmd_clear, "cls" => :cmd_clear,
          "config" => :cmd_config,
          "stats" => :cmd_stats
        }.freeze

        # @return [Lutaml::UmlRepository::Repository] The explored repository
        attr_reader :repository

        # @return [Hash] Display configuration
        attr_reader :config

        # @return [Hash] Name -> bookmarked target
        attr_reader :bookmarks

        # @return [Array<String>] Package paths visited, oldest first
        attr_reader :path_history

        # @return [LineEditor] Source of the input lines
        attr_reader :line_editor

        attr_reader :navigation, :query, :bookmarks_cmd, :export, :help

        # @return [String] Package path the shell is currently in
        attr_accessor :current_path

        # @return [Array<String>, nil] Qualified names of the last results
        attr_accessor :last_results

        # @param lur_path_or_repo [String, Lutaml::UmlRepository::Repository]
        #   LUR package path, or an already loaded repository
        # @param config [Hash, nil] Display configuration
        # @option config [Boolean] :color (true) Color the prompt
        # @option config [Boolean] :icons (true) Prefix output with icons
        # @param line_editor [LineEditor, nil] Input source; line editing
        #   for an interactive terminal, plain reading for piped input
        # @param history_file [String, nil] Where an interactive session
        #   keeps its input history; nil disables persistence
        def initialize(lur_path_or_repo, config: nil, line_editor: nil,
                       history_file: HISTORY_FILE)
          @config = default_config.merge(config || {})
          @repository = load_repository(lur_path_or_repo)
          @line_editor = line_editor || LineEditor.for($stdin)
          # A piped session runs a script, not a conversation: it neither
          # loads nor rewrites the history of the interactive ones.
          @history_file = @line_editor.interactive? ? history_file : nil

          @current_path = ROOT_PATH
          @bookmarks = {}
          @last_results = nil
          # Locations left behind by moves, newest last
          @path_history = []
          @running = false

          init_commands
          load_history
        end

        # Run the shell until `exit` or the end of the input
        #
        # @return [void]
        def start
          @running = true
          @help.display_welcome

          run_repl_loop

          save_history
          puts "\nGoodbye!"
        end

        private

        def default_config
          {
            color: true,
            icons: true,
            show_counts: true,
            page_size: 50,
          }
        end

        def load_repository(lur_path_or_repo)
          return lur_path_or_repo unless lur_path_or_repo.is_a?(String)

          OutputFormatter.progress("Loading repository")
          repository = Lutaml::UmlRepository::Repository.from_package(
            lur_path_or_repo,
          )
        rescue StandardError => e
          OutputFormatter.progress_abort
          raise Thor::Error, "Failed to load repository: #{e.message}"
        else
          OutputFormatter.progress_done
          repository
        end

        def init_commands
          @navigation = NavigationCommands.new(self)
          @query = QueryCommands.new(self)
          @bookmarks_cmd = BookmarkCommands.new(self)
          @export = ExportHandler.new(self)
          @help = HelpDisplay.new(self)
        end

        def run_repl_loop
          while @running
            begin
              input = line_editor.read(prompt)
              break if input.nil?
              next if input.strip.empty?

              execute_command(input.strip)
            rescue Interrupt
              handle_interrupt
            rescue StandardError => e
              handle_error(e)
            end
          end
        end

        def execute_command(input)
          parts = input.split(/\s+/)
          command = parts[0].downcase
          args = parts[1..]

          return stop if EXIT_COMMANDS.include?(command)

          handler = COMMAND_DISPATCH[command]
          method_name = METHOD_MAP[command]
          if handler && method_name
            public_send(handler).public_send(method_name, args)
          else
            puts OutputFormatter.warning("Unknown command: #{command}")
            puts "Type 'help' for available commands"
          end
        end

        def stop
          @running = false
        end

        def handle_interrupt
          puts "\nUse 'exit' or 'quit' to exit the shell"
        end

        def handle_error(error)
          puts OutputFormatter.error("Error: #{error.message}")
          puts error.backtrace.first(3).join("\n") if ENV["DEBUG"]
        end

        def prompt
          path_display = @current_path == ROOT_PATH ? "/" : "/#{@current_path}"
          prompt_text = "lutaml[#{path_display}]> "
          return prompt_text unless @config[:color]

          OutputFormatter.colorize(prompt_text, :green)
        end

        def load_history
          return unless @history_file && File.exist?(@history_file)

          File.readlines(@history_file).each do |line|
            line_editor.add_history(line.chomp)
          end
        rescue StandardError => e
          warn "Warning: Could not load history: #{e.message}" if ENV["DEBUG"]
        end

        def save_history
          return unless @history_file

          lines = line_editor.history.last(MAX_HISTORY)
          File.write(@history_file, lines.join("\n"))
        rescue StandardError => e
          warn "Warning: Could not save history: #{e.message}" if ENV["DEBUG"]
        end
      end
    end
  end
end
