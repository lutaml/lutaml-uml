# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # ReplCommand starts interactive REPL shell.
      class ReplCommand
        include SharedHelpers

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Start an interactive shell for exploring the model.

          Type 'help' in the shell for its commands, 'exit' to leave it.

          Examples:
            lutaml uml repl model.lur
            lutaml uml repl model.lur --no-color
          DESC

          thor_class.option :color, type: :boolean, default: true,
                                    desc: "Enable colored output"
          thor_class.option :icons, type: :boolean, default: true,
                                    desc: "Enable icons in output"
        end

        def run(lur_path)
          guard("Shell") do
            shell_config = {
              color: options[:color],
              icons: options[:icons],
            }
            InteractiveShell.new(lur_path, config: shell_config).start
          end
        end
      end
    end
  end
end
