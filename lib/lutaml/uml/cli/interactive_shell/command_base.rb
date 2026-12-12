# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        # CommandBase gives every shell command object its view of the
        # shell: the repository, the current location, and the display
        # configuration.
        class CommandBase
          # @return [InteractiveShell] The shell this command belongs to
          attr_reader :shell

          # @param shell [InteractiveShell] The shell this command belongs to
          def initialize(shell)
            @shell = shell
          end

          def repository = shell.repository
          def current_path = shell.current_path

          def current_path=(path)
            shell.current_path = path
          end

          def config = shell.config
          def bookmarks = shell.bookmarks
          def last_results = shell.last_results

          def last_results=(results)
            shell.last_results = results
          end

          def path_history = shell.path_history
          def line_editor = shell.line_editor
        end
      end
    end
  end
end
