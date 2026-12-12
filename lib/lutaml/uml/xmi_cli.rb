# frozen_string_literal: true

module Lutaml
  module Uml
    # XmiCli is the deprecated `lutaml xmi` spelling of {Lutaml::Uml::Cli}:
    # the umbrella-era CLI exposed the uml commands under `xmi` before they
    # were renamed. It runs the same commands and announces the deprecation
    # on stderr.
    #
    # It is a sibling of Cli, not a class nested in it: Thor appends the
    # commands of the Thor classes nested in a class to that class's own
    # help, and this alias's copy of them does not belong in
    # `lutaml uml --help`.
    class XmiCli < Cli
      SUBCOMMAND = "xmi"

      DESCRIPTION = "Deprecated alias of uml, use 'lutaml uml' instead"

      NOTICE = "The 'xmi' command is deprecated and will be removed in " \
               "a future version; use 'lutaml uml' instead."

      # Thor derives a usage line from the command's ancestor name, and
      # the commands inherited from Cli still carry `uml`. The alias
      # keeps its own copy of each command, named after itself.
      Cli.commands.each_value do |command|
        commands[command.name] = command.dup.tap do |copy|
          copy.ancestor_name = SUBCOMMAND
        end
      end

      class << self
        def dispatch(command, given_args, given_opts, config)
          warn NOTICE
          super
        end
      end
    end
  end
end
