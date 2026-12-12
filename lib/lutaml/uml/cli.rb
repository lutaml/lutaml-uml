# frozen_string_literal: true

require "thor"
require "lutaml/uml"
require "lutaml/uml_repository"

module Lutaml
  module Uml
    # The `lutaml uml` subcommands (lutaml/lutaml#1573): repository
    # operations over LUR (LutaML UML Repository) packages.
    #
    # The class reaches the `lutaml` executable through the CLI root's
    # registration seam (see {register_into}); XMI and QEA sources are
    # parsed by the companion `ea` gem, so every command here takes a
    # `.lur` package that was built beforehand.
    #
    # This class is a thin delegation layer: each command declares its own
    # Thor surface and behavior in its command class, keeping the Thor
    # integration separate from the repository logic it drives.
    class Cli < Thor
      # The name this class is registered under at the lutaml CLI root.
      SUBCOMMAND = "uml"

      # The description the lutaml CLI root lists for this subcommand.
      DESCRIPTION = "UML repository operations over LUR packages " \
                    "(the lutaml-uml gem)"

      autoload :ElementIdentifier, "lutaml/uml/cli/element_identifier"
      autoload :EnhancedFormatter, "lutaml/uml/cli/enhanced_formatter"
      autoload :InteractiveShell, "lutaml/uml/cli/interactive_shell"
      autoload :OutputFormatter, "lutaml/uml/cli/output_formatter"
      autoload :ResourceRegistry, "lutaml/uml/cli/resource_registry"
      autoload :SharedHelpers, "lutaml/uml/cli/shared_helpers"
      autoload :DiagramCommand, "lutaml/uml/cli/diagram_command"
      autoload :ExportCommand, "lutaml/uml/cli/export_command"
      autoload :FindCommand, "lutaml/uml/cli/find_command"
      autoload :InfoCommand, "lutaml/uml/cli/info_command"
      autoload :InspectCommand, "lutaml/uml/cli/inspect_command"
      autoload :LsCommand, "lutaml/uml/cli/ls_command"
      autoload :ReplCommand, "lutaml/uml/cli/repl_command"
      autoload :SearchCommand, "lutaml/uml/cli/search_command"
      autoload :SpaCommand, "lutaml/uml/cli/spa_command"
      autoload :StatsCommand, "lutaml/uml/cli/stats_command"
      autoload :TreeCommand, "lutaml/uml/cli/tree_command"
      autoload :ValidateCommand, "lutaml/uml/cli/validate_command"

      class << self
        # A failing command must exit non-zero when the class is started
        # on its own. (Started through the lutaml CLI root, the root's own
        # `exit_on_failure?` governs the exit status.)
        def exit_on_failure?
          true
        end

        # Contribute this class to the lutaml CLI root through its
        # registration seam: once under `uml`, and once more behind the
        # deprecated `xmi` alias.
        #
        # @param root [Class] the lutaml CLI root, `Lutaml::CLI`
        # @return [void]
        def register_into(root)
          root.register_subcommand(self, SUBCOMMAND, DESCRIPTION)
          root.register_subcommand(Lutaml::Uml::XmiCli,
                                   Lutaml::Uml::XmiCli::SUBCOMMAND,
                                   Lutaml::Uml::XmiCli::DESCRIPTION)
        end
      end

      # ===================================================================
      # RESOURCE LIFECYCLE COMMANDS
      # ===================================================================

      desc "info LUR", "Show package metadata"
      InfoCommand.add_options_to(self)
      def info(lur_path)
        InfoCommand.new(options.to_h).run(lur_path)
      end

      desc "validate LUR", "Validate LUR package"
      ValidateCommand.add_options_to(self)
      def validate(lur_path)
        ValidateCommand.new(options.to_h).run(lur_path)
      end

      # ===================================================================
      # VIEWING COMMANDS
      # ===================================================================

      # The command names in use: `t` is short for `tree`, and `ls` and
      # `inspect` are served by `list` and `inspect_element` — `inspect`
      # itself has to stay Object#inspect on the Thor instance.
      map "ls" => :list
      map "t" => :tree
      map "inspect" => :inspect_element

      desc "ls LUR [PATH]", "List elements in repository"
      LsCommand.add_options_to(self)
      def list(lur_path, path = nil)
        LsCommand.new(options.to_h).run(lur_path, path)
      end

      desc "inspect LUR ELEMENT", "Show detailed element information"
      InspectCommand.add_options_to(self)
      def inspect_element(lur_path, element_id)
        InspectCommand.new(options.to_h).run(lur_path, element_id)
      end

      desc "tree LUR [PATH]", "Show hierarchical tree view"
      TreeCommand.add_options_to(self)
      def tree(lur_path, path = nil)
        TreeCommand.new(options.to_h).run(lur_path, path)
      end

      desc "stats LUR", "Show repository statistics"
      StatsCommand.add_options_to(self)
      def stats(lur_path)
        StatsCommand.new(options.to_h).run(lur_path)
      end

      desc "diagram ACTION LUR", "Diagram commands (list)"
      DiagramCommand.add_options_to(self)
      def diagram(action, lur_path = nil)
        DiagramCommand.new(options.to_h).run(action, lur_path)
      end

      # ===================================================================
      # QUERY COMMANDS
      # ===================================================================

      desc "search LUR QUERY", "Full-text search in model"
      SearchCommand.add_options_to(self)
      def search(lur_path, query)
        SearchCommand.new(options.to_h).run(lur_path, query)
      end

      desc "find LUR", "Find elements by criteria"
      FindCommand.add_options_to(self)
      def find(lur_path)
        FindCommand.new(options.to_h).run(lur_path)
      end

      # ===================================================================
      # OUTPUT COMMANDS
      # ===================================================================

      desc "export LUR", "Export to structured formats"
      ExportCommand.add_options_to(self)
      def export(lur_path)
        ExportCommand.new(options.to_h).run(lur_path)
      end

      desc "build-spa LUR", "Generate interactive SPA browser (single file)"
      SpaCommand.add_options_to(self)
      def build_spa(lur_path)
        SpaCommand.new(options.to_h).run(lur_path)
      end

      # ===================================================================
      # DEVELOPMENT COMMANDS
      # ===================================================================

      desc "repl LUR", "Start interactive REPL shell"
      ReplCommand.add_options_to(self)
      def repl(lur_path)
        ReplCommand.new(options.to_h).run(lur_path)
      end

      # Name the commands after the subcommand they belong to, so that the
      # usage lines read `lutaml uml info LUR` however this class is
      # started. (The lutaml CLI root stamps the same name when it
      # registers the class.)
      commands.each_value { |command| command.ancestor_name = SUBCOMMAND }
    end
  end
end

# Family seam (lutaml/lutaml#1573): register with the lutaml CLI root as
# soon as this class exists. Lutaml::Uml's entry file loads this file
# through its autoload when the root arrives after the library; the
# registration here covers the root requiring this file directly.
begin
  require "lutaml/cli"
rescue LoadError
  # The installed lutaml gem has no CLI root: the class is not registered.
else
  Lutaml::Uml::Cli.register_into(Lutaml::CLI)
end
