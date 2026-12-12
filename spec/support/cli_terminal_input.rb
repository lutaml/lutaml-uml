# frozen_string_literal: true

# A pipe is not a terminal. This stream reports being one, the way the
# stdin of an interactive shell session does.
class CliTerminalInput < StringIO
  def tty?
    true
  end
end
