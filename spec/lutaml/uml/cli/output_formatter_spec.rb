# frozen_string_literal: true

require "spec_helper"
require "json"
require "lutaml/uml/cli"

RSpec.describe Lutaml::Uml::Cli::OutputFormatter do
  let(:rows) do
    [
      { type: "class", name: "ModelRoot::Core::Building",
        package: "ModelRoot::Core" },
      { type: "attribute", name: "ModelRoot::Core::Building::name",
        package: nil },
    ]
  end

  describe ".format_array_table" do
    it "draws a column per key, as wide as its widest cell" do
      table = described_class.format_array_table(
        [{ a: "1", b: "22" }, { a: "333", b: "4" }],
      )

      expect(table).to eq("a   | b\n--------\n1   | 22\n333 | 4")
    end

    it "keeps the columns aligned and leaves a missing cell empty" do
      lines = described_class.format_array_table(rows).lines.map(&:chomp)

      expect(lines.first).to start_with("type")
      expect(lines.first).to end_with("| package")
      expect(lines[1]).to match(/\A-+\z/)
      expect(lines[2]).to start_with("class     | ModelRoot::Core::Building")
      expect(lines[2].length).to eq(lines[1].length)
      expect(lines[2].index("|")).to eq(lines.first.index("|"))
      expect(lines[3]).to end_with("|")
    end

    it "puts the title above the table" do
      table = described_class.format_array_table(rows, title: "Matches")

      expect(table.lines.first).to eq("Matches\n")
    end

    it "is empty for no rows" do
      expect(described_class.format_array_table([])).to eq("")
    end
  end

  describe ".format_table" do
    it "draws a hash as two columns" do
      table = described_class.format_table(total_classes: 3, total_enums: 1)

      expect(table).to eq("total_classes : 3\ntotal_enums   : 1")
    end

    it "draws a list of scalars as one column" do
      expect(described_class.format_table(%w[Core Extended]))
        .to eq("value\n--------\nCore\nExtended")
    end
  end

  describe ".format" do
    it "gives YAML and JSON the same shape, with string keys" do
      data = [{ name: "Building", nested: { total: 1 } }]

      expect(YAML.safe_load(described_class.format(data, format: "yaml")))
        .to eq(JSON.parse(described_class.format(data, format: "json")))
    end

    it "names a model element it cannot serialize" do
      element = Lutaml::Uml::Package.new(name: "Core")

      expect(described_class.convert_to_plain_hash(element)).to eq("Core")
    end

    it "joins a list as text" do
      expect(described_class.format(%w[Core Extended], format: "text"))
        .to eq("Core\nExtended")
    end

    it "rejects an unknown format" do
      expect { described_class.format([], format: "yml") }
        .to raise_error(ArgumentError, /Unknown output format: yml/)
    end
  end

  describe ".format_tree" do
    let(:tree) do
      {
        name: "Core",
        classes_count: 2,
        diagrams_count: 0,
        children: [
          { name: "Types", classes_count: 0, diagrams_count: 1, children: [] },
          { name: "Empty", children: [] },
        ],
      }
    end

    it "draws the counts of a node and its children" do
      rendered = described_class.format_tree(tree)

      expect(rendered).to eq(
        "└── Core (2 classes)\n    " \
        "├── Types (1 diagrams)\n    " \
        "└── Empty",
      )
    end

    it "leaves the counts out on request" do
      expect(described_class.format_tree(tree, show_counts: false))
        .to eq("└── Core\n    ├── Types\n    └── Empty")
    end
  end

  describe ".format_stats" do
    it "reports every count of the statistics" do
      stats = { total_packages: 4, total_classes: 3, total_attributes: 5 }
      text = described_class.format_stats(stats)

      expect(text).to include("Total Packages:    4")
      expect(text).to include("Total Classes:     3")
      expect(text).to include("Total Attributes:   5")
    end

    it "has no statistics to report" do
      expect(described_class.format_stats(nil)).to eq("No statistics available")
    end
  end

  describe "progress" do
    def show_progress(message)
      described_class.progress(message)
      described_class.progress_done
    end

    it "goes to stderr, so that it never mixes into the result" do
      expect { show_progress("Loading repository") }
        .to output(/\A⋯ Loading repository\.\.\. ✓\n\z/).to_stderr
      expect { show_progress("Loading repository") }.not_to output.to_stdout
    end

    it "marks an interrupted operation as failed" do
      expect do
        described_class.progress("Exporting")
        described_class.progress_abort
      end.to output(/Exporting\.\.\. ✗\n\z/).to_stderr
    end

    it "closes no line when no operation is pending" do
      expect { described_class.progress_abort }.not_to output.to_stderr
    end
  end
end
