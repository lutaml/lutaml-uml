# frozen_string_literal: true

require "spec_helper"
require "lutaml/uml/cli"

# The umbrella CLI exposed the uml commands under `xmi` before they were
# renamed; the spelling is kept as a deprecated alias.
RSpec.describe Lutaml::Uml::XmiCli do
  let(:lur_path) { CliModelFixture::LUR_PATH }

  it "is the uml subcommands" do
    expect(described_class).to be < Lutaml::Uml::Cli
  end

  it "runs the uml commands and announces the deprecation" do
    expect { described_class.start(["ls", lur_path]) }
      .to output(a_string_including("Core", "Extended")).to_stdout
      .and output(/'xmi' command is deprecated/).to_stderr
  end

  it "shows the alias in its usage lines" do
    expect { described_class.start(["--help"]) }
      .to output(/xmi ls LUR \[PATH\]/).to_stdout
  end

  it "is registered under uml and xmi with the lutaml CLI root" do
    registrations = []
    root = Class.new do
      define_singleton_method(:register_subcommand) do |klass, name, _desc|
        registrations << [klass, name]
      end
    end

    Lutaml::Uml::Cli.register_into(root)

    expect(registrations).to eq([[Lutaml::Uml::Cli, "uml"],
                                 [described_class, "xmi"]])
  end
end
