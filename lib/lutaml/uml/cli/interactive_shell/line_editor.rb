# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      class InteractiveShell
        # LineEditor supplies the input lines the shell executes.
        #
        # WithReadline is used for an interactive terminal whenever the
        # readline library can be loaded (line editing and history); Plain
        # reads plain lines from the input stream — for pipes and scripts,
        # whose stdout must stay free of prompts and cursor sequences, and
        # for Rubies where readline is no longer a default gem.
        class LineEditor
          autoload :Plain,
                   "lutaml/uml/cli/interactive_shell/line_editor/plain"
          autoload :WithReadline,
                   "lutaml/uml/cli/interactive_shell/line_editor/with_readline"

          # The line editor for the given input stream
          #
          # @param input [IO] Stream the lines are read from
          # @return [LineEditor]
          def self.for(input)
            use_readline = input.tty? && readline_available?
            (use_readline ? WithReadline : Plain).new(input)
          end

          # Whether the readline library can be loaded in this Ruby
          #
          # @return [Boolean]
          def self.readline_available?
            !readline_class.nil?
          end

          # @return [IO] Stream the lines are read from
          attr_reader :input

          # @param input [IO] Stream the lines are read from
          def initialize(input)
            @input = input
          end

          # Whether the input stream is an interactive terminal
          #
          # @return [Boolean]
          def interactive?
            input.tty?
          end

          # Read one line
          #
          # @param prompt [String] Prompt shown before the line
          # @return [String, nil] The line without its newline, or nil at
          #   the end of the input
          def read(prompt)
            raise NotImplementedError, "#{self.class} must implement #read"
          end

          # Lines entered so far, oldest first
          #
          # @return [Array<String>]
          def history
            raise NotImplementedError, "#{self.class} must implement #history"
          end

          # Add a line to the history
          #
          # @param line [String] Line to add
          # @return [void]
          def add_history(line)
            raise NotImplementedError,
                  "#{self.class} must implement #add_history"
          end

          # Whole words that complete the given word
          #
          # @param word [String] Word being typed
          # @return [Array<String>]
          def completions(word)
            InteractiveShell::COMMANDS.grep(/\A#{Regexp.escape(word)}/)
          end

          class << self
            private

            # The readline-backed editor, or nil when readline cannot load
            def readline_class
              without_removal_notice { require "readline" }
              WithReadline
            rescue LoadError
              nil
            end

            # `readline` leaves the default gems in Ruby 4.0, where it is a
            # bundled gem that a plain bundle does not carry. Loading it
            # from the standard library on Ruby 3.4 prints that removal
            # notice, which would open every shell session; it is silenced
            # for this one require.
            def without_removal_notice
              verbose = $VERBOSE
              $VERBOSE = nil
              yield
            ensure
              $VERBOSE = verbose
            end
          end
        end
      end
    end
  end
end
