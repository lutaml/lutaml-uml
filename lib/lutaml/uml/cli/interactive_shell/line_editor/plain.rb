# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        class LineEditor
          # Plain reads one line per read call from the input stream, with
          # no line editing.
          class Plain < LineEditor
            # @return [Array<String>] Lines entered so far, oldest first
            attr_reader :history

            def initialize(input)
              super
              @history = []
            end

            # A prompt is only printed for a terminal: piped input must
            # leave stdout to the command output.
            def read(prompt)
              if input.tty?
                print prompt
                $stdout.flush
              end
              line = input.gets
              return if line.nil?

              line = line.chomp
              add_history(line)
              line
            end

            def add_history(line)
              return if line.empty?
              return if @history.last == line

              @history << line
            end
          end
        end
      end
    end
  end
end
