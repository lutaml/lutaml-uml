# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "lutaml/uml/cli"

# The interactive shell behind `lutaml uml repl`.
RSpec.describe Lutaml::Uml::Cli::InteractiveShell do
  let(:lur_path) { CliModelFixture::LUR_PATH }
  let(:repository) { Lutaml::UmlRepository::Repository.from_package(lur_path) }
  let(:output_dir) { Dir.mktmpdir("lutaml-uml-repl") }

  after { FileUtils.remove_entry(output_dir) if File.directory?(output_dir) }

  # Run the shell over the commands typed into it — or over the given
  # input stream — without icons, and return what it printed.
  def run_shell(commands, history_file: nil, input: nil)
    editor = described_class::LineEditor::Plain.new(
      input || StringIO.new(commands.map { |command| "#{command}\n" }.join),
    )
    shell = described_class.new(
      repository,
      config: { icons: false, color: false },
      line_editor: editor,
      history_file: history_file,
    )
    captured = StringIO.new
    original_stdout = $stdout
    $stdout = captured
    shell.start
    captured.string
  ensure
    $stdout = original_stdout
  end

  # The location lines a session printed, in the order it printed them
  def location_lines(output)
    output.lines.map(&:chomp).grep(/\A(Changed to: )?ModelRoot/)
  end

  describe "navigation" do
    it "moves into packages by absolute path and comes back" do
      output = run_shell(["cd Core", "pwd", "cd Types", "pwd", "back",
                          "pwd", "back", "pwd"])

      expect(location_lines(output)).to eq([
                                             "Changed to: ModelRoot::Core",
                                             "ModelRoot::Core",
                                             "Changed to: ModelRoot::Core::Types",
                                             "ModelRoot::Core::Types",
                                             "Changed to: ModelRoot::Core",
                                             "ModelRoot::Core",
                                             "Changed to: ModelRoot",
                                             "ModelRoot",
                                           ])
    end

    it "lists the packages of the current location" do
      output = run_shell(["cd Core", "ls"])

      expect(output).to include("Types")
      expect(output).not_to include("Extended")
    end

    it "goes up to the parent and back to where it came from" do
      output = run_shell(["cd Core::Types", "pwd", "up", "back", "pwd"])

      expect(location_lines(output)).to eq([
                                             "Changed to: ModelRoot::Core::Types",
                                             "ModelRoot::Core::Types",
                                             "Changed to: ModelRoot::Core",
                                             "Changed to: ModelRoot::Core::Types",
                                             "ModelRoot::Core::Types",
                                           ])
    end

    it "resolves a path relative to the current location" do
      output = run_shell(["cd Core", "cd ./Types", "pwd",
                          "cd ../../Extended", "pwd"])

      expect(location_lines(output)).to eq([
                                             "Changed to: ModelRoot::Core",
                                             "Changed to: ModelRoot::Core::Types",
                                             "ModelRoot::Core::Types",
                                             "Changed to: ModelRoot::Extended",
                                             "ModelRoot::Extended",
                                           ])
    end

    it "reports a package that does not exist" do
      expect(run_shell(["cd Nowhere"]))
        .to include("Package not found: ModelRoot::Nowhere")
    end

    it "has no previous location at the top" do
      expect(run_shell(["back"])).to include("No previous location")
    end

    it "draws the package tree of the current location" do
      output = run_shell(["tree"])

      expect(output).to include("└── ModelRoot")
      expect(output).to include("├── Core (2 classes, 1 diagrams)")
    end
  end

  describe "querying" do
    it "finds classes and remembers them as the last results" do
      output = run_shell(["find Build", "results"])

      expect(output).to include("Found 1 class(es):")
      expect(output).to include("  1. ModelRoot::Core::Building")
      expect(output).to include("Last results (1):")
    end

    it "shows a numbered result" do
      output = run_shell(["find Build", "show 1"])

      expect(output).to include("Class: ModelRoot::Core::Building")
      expect(output).to include("- address: Address")
    end

    it "shows every group a full-text search returns" do
      output = run_shell(["search address"])

      expect(output).to include("Class Results (1):")
      expect(output).to include("  1. ModelRoot::Core::Address")
      expect(output).to include("Attribute Results (1):")
      expect(output).to include(
        "ModelRoot::Core::Building::address : Address",
      )
    end

    it "shows an association by its two ends" do
      output = run_shell(["search owns"])

      expect(output).to include("Association Results (1):")
      expect(output).to include("Building → Address")
    end

    it "reports a search without results" do
      expect(run_shell(["search nothing-here"]))
        .to include("No results found for 'nothing-here'")
    end

    it "shows the classes of a package" do
      output = run_shell(["show package ModelRoot::Core"])

      expect(output).to include("Package: ModelRoot::Core")
      expect(output).to include("Classes (2):")
    end
  end

  describe "bookmarks" do
    it "keeps a class as a bookmark and shows it again" do
      output = run_shell(["find Build", "bookmark add b1", "bookmark list",
                          "bm b1"])

      expect(output).to include("Bookmark 'b1' added: ModelRoot::Core::Building")
      expect(output).to include("b1 → ModelRoot::Core::Building")
      expect(output.scan("Class: ModelRoot::Core::Building").size).to eq(1)
    end

    it "keeps the current location as a bookmark and returns to it" do
      output = run_shell(["cd Core", "bookmark add here", "root", "bm here",
                          "pwd"])

      expect(output.lines.map(&:chomp).grep(/\A(✓ Bookmark |Changed to: )/))
        .to eq([
                 "Changed to: ModelRoot::Core",
                 "✓ Bookmark 'here' added: ModelRoot::Core",
                 "Changed to: ModelRoot",
                 "Changed to: ModelRoot::Core",
               ])
    end
  end

  describe "export of the last results" do
    it "writes the last results in the requested format" do
      json_path = File.join(output_dir, "last.json")
      run_shell(["find Build", "export last json #{json_path}"])

      expect(JSON.parse(File.read(json_path)))
        .to eq(["ModelRoot::Core::Building"])
    end

    it "requires results to export" do
      expect(run_shell(["export last json out.json"]))
        .to include("No results to export")
    end

    it "rejects an unsupported format" do
      output = run_shell(["find Build", "export last xml out.xml"])

      expect(output).to include("Unsupported format: xml (csv|json|yaml)")
    end
  end

  describe "help and utilities" do
    it "shows the help of one command" do
      expect(run_shell(["help cd"]))
        .to include("cd PATH           Change to package path")
    end

    it "reports a command without a help entry" do
      expect(run_shell(["help no-such-command"]))
        .to include("Unknown command: no-such-command")
    end

    it "reports an unknown command" do
      expect(run_shell(["frobnicate"]))
        .to include("Unknown command: frobnicate")
    end

    it "shows the statistics" do
      expect(run_shell(["stats"])).to include("Repository Statistics")
    end

    it "lists the commands entered so far" do
      output = run_shell(["pwd", "history"])

      expect(output).to include("1. pwd")
      expect(output).to include("2. history")
    end
  end

  describe "input history" do
    let(:history_path) { File.join(output_dir, "history") }

    it "is kept for an interactive session" do
      File.write(history_path, "old\n")
      input = CliTerminalInput.new("pwd\nexit\n")
      run_shell([], history_file: history_path, input: input)

      expect(File.readlines(history_path).map(&:chomp))
        .to eq(%w[old pwd exit])
    end

    it "is not kept for a piped session" do
      run_shell(["pwd", "exit"], history_file: history_path)

      expect(File.exist?(history_path)).to be(false)
    end
  end

  describe "run as `lutaml uml repl`" do
    let(:home) { Dir.mktmpdir("lutaml-uml-repl-home") }

    after { FileUtils.remove_entry(home) if File.directory?(home) }

    it "runs the commands it is given and leaves the history alone" do
      stdout, _stderr, status = run_cli(
        "repl", lur_path,
        stdin: "pwd\ncd Core\npwd\nexit\n",
        env: { "HOME" => home }
      )

      expect(status).to be_success
      expect(stdout).to include("LutaML Interactive Shell (REPL)")
      expect(stdout).to include("Changed to: ModelRoot::Core")
      expect(stdout).to include("Goodbye!")
      expect(stdout).not_to match(/\e/) # no cursor control sequences
      expect(File.exist?(File.join(home, ".lutaml-uml-history")))
        .to be(false)
    end

    it "answers a missing package with an error" do
      _stdout, stderr, status = run_cli("repl", "/nowhere/model.lur")

      expect(status).not_to be_success
      expect(stderr).to include("Package file not found: /nowhere/model.lur")
    end
  end
end
