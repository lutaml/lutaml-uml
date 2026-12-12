# frozen_string_literal: true

require "spec_helper"
require "fileutils"
require "json"
require "lutaml/uml/cli"

# lutaml/lutaml#1573: the uml subcommands of the lutaml CLI, ported from
# the umbrella CLI. Every command runs against the committed LUR fixture
# in a subprocess — a fresh Ruby, the default adapters, a real exit status.
RSpec.describe Lutaml::Uml::Cli do
  let(:lur_path) { CliModelFixture::LUR_PATH }

  # Command -> the usage line `uml --help` lists for it
  let(:ported_commands) do
    {
      "info" => "info LUR",
      "validate" => "validate LUR",
      "ls" => "ls LUR [PATH]",
      "inspect" => "inspect LUR ELEMENT",
      "tree" => "tree LUR [PATH]",
      "stats" => "stats LUR",
      "diagram" => "diagram ACTION LUR",
      "search" => "search LUR QUERY",
      "find" => "find LUR",
      "export" => "export LUR",
      "build-spa" => "build-spa LUR",
      "repl" => "repl LUR",
    }
  end

  let(:output_dir) { Dir.mktmpdir("lutaml-uml-cli") }

  after { FileUtils.remove_entry(output_dir) if File.directory?(output_dir) }

  # The result rows of a `search` table: one per result, starting with
  # the element's type (the header row starts with "type")
  def result_rows(stdout)
    stdout.lines.map(&:chomp).grep(/\A(class|attribute|association) +\| /)
  end

  describe "--help" do
    it "lists every ported subcommand", :aggregate_failures do
      stdout, _stderr, status = run_cli("--help")

      expect(status).to be_success
      ported_commands.each_value do |usage|
        expect(stdout).to include("lutaml uml #{usage}")
      end
    end

    it "lists none of the commands the ea gem owns" do
      stdout, _stderr, _status = run_cli("--help")

      expect(stdout).not_to match(/lutaml uml (build|verify|serve) /)
    end

    it "describes one command on request" do
      stdout, _stderr, _status = run_cli("help", "info")

      expect(stdout).to include("lutaml uml info LUR")
      expect(stdout).to include("--format=FORMAT")
    end
  end

  describe "info" do
    it "shows the package metadata and the model counts" do
      stdout, _stderr, _status = run_cli("info", lur_path)

      expect(stdout).to include("Name:          CliModel")
      expect(stdout).to include("Version:       1.0")
      expect(stdout).to include("Authors:       Lutaml Spec Author")
      expect(stdout).to include("Classes:        3")
      expect(stdout).to include("Diagrams:       1")
    end

    it "reports the metadata and the statistics as JSON on stdout only" do
      stdout, stderr, _status = run_cli("info", lur_path, "--format", "json")

      report = JSON.parse(stdout)
      expect(report.dig("metadata", "name")).to eq("CliModel")
      expect(report.dig("statistics", "total_classes")).to eq(3)
      expect(stdout).not_to include("Loading repository")
      expect(stderr).to include("Loading repository")
    end
  end

  describe "validate" do
    it "reports the unresolved type and the external reference" do
      stdout, _stderr, status = run_cli("validate", lur_path)

      expect(status).to be_success
      expect(stdout).to include("Package has validation issues")
      expect(stdout).to include("Unresolved type reference: 'Employee' " \
                                "in ModelRoot::Core::Building.manager")
      expect(stdout).to include("External Type References (1):")
      expect(stdout).to include(
        "ModelRoot::Core::Building | manager        | Employee",
      )
    end

    it "exits with an error under --strict" do
      stdout, stderr, status = run_cli("validate", lur_path, "--strict")

      expect(status).not_to be_success
      expect(stdout).to include("Package has validation issues")
      expect(stderr).to include("Package validation failed")
    end

    it "shows the type resolution of every attribute under --verbose" do
      stdout, _stderr, _status = run_cli("validate", lur_path, "--verbose")

      expect(stdout).to include("Detailed Type Validation:")
      expect(stdout).to include("manager: Employee")
      expect(stdout).to include("(not found)")
    end

    it "writes a JSON report to the given file" do
      report_path = File.join(output_dir, "report.json")
      stdout, _stderr, _status = run_cli("validate", lur_path, "--format",
                                         "json", "-o", report_path)

      report = JSON.parse(File.read(report_path))
      expect(report["valid"]).to be(false)
      expect(report["errors"].size).to eq(1)
      expect(report["external_references"].first["referenced_type"])
        .to eq("Employee")
      expect(stdout).to include("Validation report saved to")
    end
  end

  describe "ls" do
    it "lists the top-level packages" do
      stdout, _stderr, _status = run_cli("ls", lur_path)

      expect(stdout.split).to eq(%w[Core Extended])
    end

    it "lists the classes of a package" do
      stdout, _stderr, _status = run_cli("ls", lur_path,
                                         "ModelRoot::Core", "--type", "classes")

      expect(stdout.split).to eq(%w[Building Address])
    end

    it "lists the diagrams" do
      stdout, _stderr, _status = run_cli("ls", lur_path, "--type", "diagrams")

      expect(stdout).to include("Core Overview")
    end

    it "keeps only the names matching --filter" do
      stdout, _stderr, _status = run_cli("ls", lur_path, "--filter", "^ext")

      expect(stdout.split).to eq(["Extended"])
    end

    it "answers an unknown element type with an error" do
      _stdout, stderr, status = run_cli("ls", lur_path, "--type", "enums")

      expect(status).not_to be_success
      expect(stderr).to include("Unknown type: enums")
    end
  end

  describe "inspect" do
    it "shows a class" do
      stdout, _stderr, _status = run_cli("inspect", lur_path,
                                         "class:ModelRoot::Core::Building")

      expect(stdout).to include("Class: Building")
      expect(stdout).to include("XMI ID:      cls_building")
    end

    it "names the class that owns an attribute" do
      stdout, _stderr, _status = run_cli(
        "inspect", lur_path, "attribute:ModelRoot::Core::Building::address"
      )

      expect(stdout).to include("Attribute: Building::address")
      expect(stdout).to include("Class:         Building")
      expect(stdout).to include("ModelRoot::Core::Address")
    end

    it "shows an enumeration and a data type" do
      enum_stdout, = run_cli("inspect", lur_path,
                             "enum:ModelRoot::Core::Types::Status")
      datatype_stdout, = run_cli("inspect", lur_path,
                                 "datatype:ModelRoot::Core::Types::Area")

      expect(enum_stdout).to include("Enumeration: Status")
      expect(enum_stdout).to include("- inactive")
      expect(datatype_stdout).to include("DataType: Area")
    end

    it "finds a qualified name given without a type prefix" do
      stdout, = run_cli("inspect", lur_path, "ModelRoot::Core::Building")

      expect(stdout).to include("Class: Building")
    end

    it "finds a package by its name given without a type prefix" do
      stdout, = run_cli("inspect", lur_path, "Core")

      expect(stdout).to include("Package: Core")
    end

    it "reports the element as structured data in another format" do
      stdout, _stderr, _status = run_cli("inspect", lur_path,
                                         "class:ModelRoot::Core::Building",
                                         "--format", "json")

      expect(JSON.parse(stdout)["name"]).to eq("Building")
    end

    it "answers a missing element with an error" do
      _stdout, stderr, status = run_cli("inspect", lur_path,
                                        "class:ModelRoot::Core::Nowhere")

      expect(status).not_to be_success
      expect(stderr).to include("Element not found")
    end
  end

  describe "tree" do
    it "draws the package hierarchy with its counts" do
      stdout, _stderr, _status = run_cli("tree", lur_path)

      expect(stdout).to include("└── Core (2 classes, 1 diagrams)")
      expect(stdout).to include("└── Types (2 classes)")
      expect(stdout).to include("└── Extended (1 classes)")
    end

    it "limits the depth on request" do
      stdout, _stderr, _status = run_cli("tree", lur_path, "--depth", "1")

      expect(stdout).to include("Core")
      expect(stdout).not_to include("Types")
    end

    it "answers a missing package with an error" do
      _stdout, stderr, status = run_cli("tree", lur_path, "ModelRoot::Nope")

      expect(status).not_to be_success
      expect(stderr).to include("Package not found: ModelRoot::Nope")
    end
  end

  describe "stats" do
    it "summarizes the repository" do
      stdout, _stderr, _status = run_cli("stats", lur_path)

      expect(stdout).to include("Total Packages:    4")
      expect(stdout).to include("Total Classes:     3")
      expect(stdout).not_to include("Quality Metrics:")
    end

    it "adds the detailed breakdown on request" do
      stdout, _stderr, _status = run_cli("stats", lur_path, "--detailed")

      expect(stdout).to include("Quality Metrics:")
      expect(stdout).to include("Most Complex Classes:")
    end
  end

  describe "search" do
    it "lists each match with its type and package" do
      stdout, _stderr, _status = run_cli("search", lur_path, "address")

      expect(stdout).to include("type      | name")
      expect(stdout).to include("class     | ModelRoot::Core::Address")
      expect(stdout).to include(
        "attribute | ModelRoot::Core::Building::address",
      )
    end

    it "keeps only the results inside --package" do
      unfiltered, = run_cli("search", lur_path, "a")
      filtered, = run_cli("search", lur_path, "a", "--package",
                          "ModelRoot::Extended")

      expect(result_rows(unfiltered).size).to be > 1
      expect(result_rows(filtered)).to eq(
        ["class | ModelRoot::Extended::Park | ModelRoot::Extended"],
      )
      expect(filtered).not_to include("ModelRoot::Core")
    end

    it "keeps the first --limit results" do
      stdout, = run_cli("search", lur_path, "a", "--limit", "1")

      expect(result_rows(stdout).size).to eq(1)
    end

    it "reports no match" do
      stdout, _stderr, status = run_cli("search", lur_path, "nothing-here")

      expect(status).to be_success
      expect(stdout).to include("No results found for 'nothing-here'")
    end

    it "answers an unsupported search type with an error" do
      _stdout, stderr, status = run_cli("search", lur_path, "Status",
                                        "--type", "enum")

      expect(status).not_to be_success
      expect(stderr).to include("Unknown search type: enum")
    end
  end

  describe "find" do
    it "finds the classes of a stereotype" do
      stdout, _stderr, _status = run_cli("find", lur_path,
                                         "--stereotype", "entity")

      expect(stdout).to eq("ModelRoot::Core::Building\n")
    end

    it "finds the classes directly inside a package" do
      stdout, _stderr, _status = run_cli("find", lur_path, "--package",
                                         "ModelRoot::Core")

      expect(stdout.split).to eq(%w[ModelRoot::Core::Building
                                    ModelRoot::Core::Address])
    end

    it "finds the classes whose name matches a pattern" do
      stdout, _stderr, _status = run_cli("find", lur_path, "--pattern",
                                         "^(Building|Address)$")

      expect(stdout.split).to eq(%w[ModelRoot::Core::Building
                                    ModelRoot::Core::Address])
    end

    it "requires a filter" do
      _stdout, stderr, status = run_cli("find", lur_path)

      expect(status).not_to be_success
      expect(stderr).to include("Please specify at least one filter")
    end
  end

  describe "export" do
    it "writes a JSON document" do
      json_path = File.join(output_dir, "model.json")
      _stdout, _stderr, status = run_cli("export", lur_path, "--format",
                                         "json", "-o", json_path)

      expect(status).to be_success
      expect(JSON.parse(File.read(json_path)).keys)
        .to contain_exactly("metadata", "packages", "classes",
                            "associations", "diagrams")
    end

    it "writes a markdown site, with the literals of an enumeration" do
      docs_path = File.join(output_dir, "docs")
      _stdout, _stderr, status = run_cli("export", lur_path, "--format",
                                         "markdown", "-o", docs_path)

      enum_page = File.read(
        Dir[File.join(docs_path, "classes", "*Status*.md")].first,
      )
      expect(status).to be_success
      expect(File.exist?(File.join(docs_path, "index.md"))).to be(true)
      expect(enum_page).to include("## Literals")
      expect(enum_page).to include("- `inactive`: Retired")
    end

    it "answers an unsupported format with an error" do
      _stdout, stderr, status = run_cli("export", lur_path, "--format",
                                        "yaml", "-o", "x.yml")

      expect(status).not_to be_success
      expect(stderr).to include("Unknown export format: yaml (json|markdown)")
    end
  end

  describe "build-spa" do
    it "generates one self-contained HTML file" do
      html_path = File.join(output_dir, "browser")
      _stdout, _stderr, status = run_cli("build-spa", lur_path,
                                         "-o", html_path)

      expect(status).to be_success
      expect(File.read("#{html_path}.html"))
        .to include("<title>UML Model Browser</title>")
    end

    it "names the site on request" do
      html_path = File.join(output_dir, "titled.html")
      _stdout, _stderr, _status = run_cli("build-spa", lur_path, "-o",
                                          html_path, "--title", "My Model")

      expect(File.read(html_path)).to include("<title>My Model</title>")
    end

    it "answers a missing configuration file with an error" do
      missing = File.join(output_dir, "missing.yml")
      _stdout, stderr, status = run_cli("build-spa", lur_path, "-o",
                                        "out.html", "--config", missing)

      expect(status).not_to be_success
      expect(stderr).to include("Configuration file not found: #{missing}")
    end
  end

  describe "diagram" do
    it "lists the diagrams" do
      stdout, _stderr, _status = run_cli("diagram", "list", lur_path)

      expect(stdout).to include("[1] Core Overview")
      expect(stdout).to include("Objects: 2")
      expect(stdout).to include("Links: 1")
    end

    it "answers the ea gem's render action with an error" do
      _stdout, stderr, status = run_cli("diagram", "render", lur_path)

      expect(status).not_to be_success
      expect(stderr).to include("Unknown action: render")
    end
  end

  describe "a rejected argument" do
    it "reports a missing package file" do
      _stdout, stderr, status = run_cli("info", "/nowhere/model.lur")

      expect(status).not_to be_success
      expect(stderr).to include("Package file not found: /nowhere/model.lur")
    end

    it "points a non-LUR source at the ea gem" do
      _stdout, stderr, status = run_cli("info", __FILE__)

      expect(status).not_to be_success
      expect(stderr).to include("is not a .lur package")
      expect(stderr).to include("ea gem")
    end

    it "reports an unknown output format" do
      _stdout, stderr, status = run_cli("stats", lur_path, "--format", "yml")

      expect(status).not_to be_success
      expect(stderr).to include("Unknown output format: yml")
    end

    it "reports an unknown command" do
      _stdout, stderr, status = run_cli("no-such-command")

      expect(status).not_to be_success
      expect(stderr).to include('Could not find command "no-such-command"')
    end
  end

  describe "the committed fixture" do
    it "is the package its builder produces" do
      committed = Lutaml::UmlRepository::Repository.from_package(lur_path)
      rebuilt = CliModelFixture.build_repository
      counts = ->(stats) { stats.except(:most_complex_classes) }

      expect(counts.call(committed.statistics))
        .to eq(counts.call(rebuilt.statistics))
      expect(committed.list_packages("ModelRoot", recursive: true).map(&:name))
        .to eq(rebuilt.list_packages("ModelRoot", recursive: true).map(&:name))
      expect(committed.all_diagrams.map(&:name))
        .to eq(rebuilt.all_diagrams.map(&:name))
    end
  end
end
