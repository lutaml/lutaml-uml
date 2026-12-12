# frozen_string_literal: true

require "fileutils"
require "open3"
require "rbconfig"
require "tmpdir"

# Runs the uml subcommands the way a user runs them: in a subprocess, with
# a fresh Ruby, the default adapters, and a real exit status.
module CliRunnerHelper
  # The gem's lib directory, pinned ahead of any installed copy
  LIB_PATH = File.expand_path("../../lib", __dir__)

  ROOT_MISSING = "the installed lutaml gem has no CLI root " \
                 "(lutaml/lutaml#1601)"

  class << self
    # A script named "lutaml", so that Thor prints the real usage lines
    # ("lutaml uml info LUR") in help output
    #
    # @return [String] Path of the runner script
    def cli_runner
      @cli_runner ||= begin
        dir = Dir.mktmpdir("lutaml-uml-cli-runner")
        at_exit { FileUtils.remove_entry(dir) if File.directory?(dir) }
        runner = File.join(dir, "lutaml")
        File.write(runner, <<~RUBY)
          require "lutaml/uml/cli"
          Lutaml::Uml::Cli.start(ARGV)
        RUBY
        runner
      end
    end

    # Whether the installed lutaml gem ships the CLI root
    #
    # @return [Boolean]
    def lutaml_cli_root_available?
      @lutaml_cli_root_available ||= begin
        _stdout, _stderr, status = Open3.capture3(
          RbConfig.ruby, "-I", LIB_PATH, "-e", 'require "lutaml/cli"'
        )
        status.success?
      end
    end
  end

  # Run the uml subcommands and return stdout, stderr, and the status
  #
  # @param args [Array<String>] Command line arguments
  # @param stdin [String, nil] Standard input of the process
  # @param env [Hash] Extra environment variables
  # @return [Array(String, String, Process::Status)]
  def run_cli(*, stdin: nil, env: {})
    Open3.capture3(env, RbConfig.ruby, "-I", CliRunnerHelper::LIB_PATH,
                   CliRunnerHelper.cli_runner, *, stdin_data: stdin)
  end

  # Run a Ruby snippet in a subprocess with the gem's lib directory pinned
  #
  # @param script [String] Ruby source
  # @return [Array(String, String, Process::Status)]
  def run_ruby(script)
    Open3.capture3(RbConfig.ruby, "-I", CliRunnerHelper::LIB_PATH, "-e",
                   script)
  end

  # Whether the installed lutaml gem ships the CLI root
  #
  # @return [Boolean]
  def lutaml_cli_root_available?
    CliRunnerHelper.lutaml_cli_root_available?
  end
end

RSpec.configure do |config|
  config.include CliRunnerHelper
end
