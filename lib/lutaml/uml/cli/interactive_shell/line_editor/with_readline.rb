# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        class LineEditor
          # WithReadline reads lines through the readline library, which
          # adds line editing, history navigation, and tab completion.
          class WithReadline < LineEditor
            def initialize(input)
              super
              setup_completion(input)
            end

            def read(prompt)
              line = ::Readline.readline(prompt, true)
              remove_consecutive_duplicate(line)
              line
            end

            def history
              ::Readline::HISTORY.to_a
            end

            def add_history(line)
              return if line.nil? || line.empty?

              ::Readline::HISTORY.push(line)
            end

            private

            # Readline already records each entered line; drop the
            # consecutive duplicates it would otherwise keep.
            def remove_consecutive_duplicate(line)
              history = ::Readline::HISTORY
              return unless line && history.length > 1
              return unless history[-2] == line

              history.pop
            end

            def setup_completion(input)
              return unless input.tty?

              ::Readline.completion_proc = proc { |word| completions(word) }
              ::Readline.completion_append_character = " "
            end
          end
        end
      end
    end
  end
end
