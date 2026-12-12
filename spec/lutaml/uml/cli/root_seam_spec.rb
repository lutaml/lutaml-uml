# frozen_string_literal: true

require "spec_helper"

# lutaml/lutaml#1573: the uml subcommands reach the `lutaml` executable
# through the CLI root's registration seam.
#
# The root ships with the lutaml gem (lutaml/lutaml#1601). Until the
# installed lutaml has it, these examples skip; they run on their own once
# it is released.
RSpec.describe "the lutaml CLI root seam" do
  let(:lur_path) { CliModelFixture::LUR_PATH }

  # A Ruby snippet run as if by a script named "lutaml", so that Thor
  # prints the real usage lines.
  def root_script(*lines)
    <<~RUBY
      $PROGRAM_NAME = "lutaml"
      require "lutaml/cli"
      #{lines.join("\n  ")}
    RUBY
  end

  it "answers `lutaml uml --help` with the uml subcommands" do
    skip CliRunnerHelper::ROOT_MISSING unless lutaml_cli_root_available?

    script = root_script('Lutaml::CLI.start(["uml", "--help"])')
    stdout, _stderr, status = run_ruby(script)

    expect(status).to be_success
    expect(stdout).to include("lutaml uml info LUR")
    expect(stdout).to include("lutaml uml repl LUR")
  end

  it "runs a uml command through the root" do
    skip CliRunnerHelper::ROOT_MISSING unless lutaml_cli_root_available?

    stdout, _stderr, status = run_ruby(
      root_script("Lutaml::CLI.start(%w[uml ls #{lur_path}])"),
    )

    expect(status).to be_success
    expect(stdout.split).to eq(%w[Core Extended])
  end

  it "registers uml and the deprecated xmi alias" do
    skip CliRunnerHelper::ROOT_MISSING unless lutaml_cli_root_available?

    stdout, _stderr, _status = run_ruby(
      root_script('Lutaml::CLI.register_family_commands_once',
                  "puts Lutaml::CLI.registered_subcommand_names"),
    )

    expect(stdout.split).to include("uml", "xmi")
  end

  it "registers both when the library is loaded before the root runs" do
    skip CliRunnerHelper::ROOT_MISSING unless lutaml_cli_root_available?

    stdout, _stderr, status = run_ruby(<<~RUBY)
      $PROGRAM_NAME = "lutaml"
      require "lutaml/cli"
      require "lutaml/uml"
      puts Lutaml::CLI.registered_subcommand_names.grep(/\\A(uml|xmi)\\z/)
    RUBY

    expect(status).to be_success
    expect(stdout.split).to contain_exactly("uml", "xmi")
  end

  it "announces the deprecation of `lutaml xmi`" do
    skip CliRunnerHelper::ROOT_MISSING unless lutaml_cli_root_available?

    stdout, stderr, status = run_ruby(
      root_script('Lutaml::CLI.start(["xmi", "--help"])'),
    )

    expect(status).to be_success
    expect(stderr).to include("'xmi' command is deprecated")
    expect(stdout).to include("lutaml xmi ls LUR")
  end
end
