# frozen_string_literal: true

require "spec_helper"
require "lutaml/uml/cli"

# The input of the interactive shell: line editing for a terminal, plain
# line reading for a pipe.
RSpec.describe Lutaml::Uml::Cli::InteractiveShell::LineEditor do
  it "reads plain lines from a pipe" do
    editor = described_class.for(StringIO.new("pwd\nls\n"))

    expect(editor).to be_a(described_class::Plain)
    expect(editor.read("> ")).to eq("pwd")
    expect(editor.read("> ")).to eq("ls")
    expect(editor.read("> ")).to be_nil
    expect(editor.history).to eq(%w[pwd ls])
  end

  it "prints no prompt for a pipe" do
    editor = described_class.for(StringIO.new("pwd\n"))

    expect { editor.read("prompt> ") }.not_to output.to_stdout
  end

  it "does not repeat a line entered twice in a row" do
    editor = described_class::Plain.new(StringIO.new("pwd\npwd\n"))
    2.times { editor.read("> ") }

    expect(editor.history).to eq(["pwd"])
  end

  it "uses readline for a terminal when the library loads" do
    editor = described_class.for(CliTerminalInput.new("pwd\n"))
    expected = if described_class.readline_available?
                 described_class::WithReadline
               else
                 described_class::Plain
               end

    expect(editor).to be_a(expected)
  end

  it "completes the commands that start with a word" do
    editor = described_class.for(StringIO.new(""))

    expect(editor.completions("c")).to contain_exactly("cd", "clear", "cls",
                                                       "config")
  end
end
