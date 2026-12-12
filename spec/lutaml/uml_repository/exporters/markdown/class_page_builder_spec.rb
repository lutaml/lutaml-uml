# frozen_string_literal: true

require "spec_helper"
require "lutaml/uml_repository/exporters/markdown/class_page_builder"
require "lutaml/uml_repository/exporters/markdown/link_resolver"

RSpec.describe Lutaml::UmlRepository::Exporters::Markdown::ClassPageBuilder do
  # Real model instances + the real LinkResolver over a hand-built
  # index hash — no doubles.
  let(:uml_class) do
    Lutaml::Uml::UmlClass.new(
      name: "Building",
      xmi_id: "class-1",
      stereotype: ["featureType"],
      definition: "A physical structure.",
    )
  end

  let(:indexes) do
    {
      Lutaml::UmlRepository::IndexKeys::CLASS_TO_QNAME => {
        "class-1" => "ModelRoot::urf::Building",
      },
      Lutaml::UmlRepository::IndexKeys::PACKAGE_TO_PATH => {
        "pkg-1" => "ModelRoot::urf",
      },
    }
  end

  let(:link_resolver) do
    Lutaml::UmlRepository::Exporters::Markdown::LinkResolver.new(indexes)
  end

  # Struct stands in for the repository — the builder only reads
  # associations via the link resolver; it never queries the repo
  # directly for class pages.
  StubRepository = Struct.new(:marker)
  let(:builder) { described_class.new(StubRepository.new, link_resolver) }

  let(:markdown) { builder.build(uml_class, "ModelRoot::urf::Building") }

  it "renders a heading with the element type and name" do
    expect(markdown).to start_with("# UmlClass: Building")
  end

  it "renders the qualified name" do
    expect(markdown).to include("**Qualified Name**: `ModelRoot::urf::Building`")
  end

  it "renders a package link derived from the qualified name" do
    expect(markdown).to include("**Package**: [ModelRoot::urf](")
  end

  it "renders the stereotype" do
    expect(markdown).to include("`featureType`")
  end

  it "renders the definition section" do
    expect(markdown).to include("## Description")
    expect(markdown).to include("A physical structure.")
  end

  it "ends with a navigation block" do
    expect(markdown).to include("---")
  end

  describe "enum literal rendering" do
    let(:document) do
      status = Lutaml::Uml::Enum.new(name: "Status", xmi_id: "enum_status")
      status.values = [
        Lutaml::Uml::Value.new(name: "active"),
        Lutaml::Uml::Value.new(name: "inactive", definition: "Retired"),
      ]
      types = Lutaml::Uml::Package.new(name: "Types", xmi_id: "pkg_types")
      types.enums << status
      Lutaml::Uml::Document.new(name: "EnumModel").tap do |doc|
        doc.packages << types
      end
    end
    let(:repository) do
      Lutaml::UmlRepository::Repository.new(document: document)
    end
    let(:link_resolver) do
      Lutaml::UmlRepository::Exporters::Markdown::LinkResolver.new(
        repository.indexes,
      )
    end
    let(:builder) { described_class.new(repository, link_resolver) }
    let(:page) do
      builder.build(repository.find_class("ModelRoot::Types::Status"),
                    "ModelRoot::Types::Status")
    end

    it "lists every literal of the enumeration with its definition" do
      expect(page).to include("## Literals")
      expect(page).to include("- `active`")
      expect(page).to include("- `inactive`: Retired")
    end
  end
end

RSpec.describe Lutaml::UmlRepository::Exporters::Markdown::ClassPageBuilder,
               "attribute type rendering" do
  let(:repository) do
    Lutaml::UmlRepository::Repository.new(
      document: create_resolution_test_document,
    )
  end
  let(:link_resolver) do
    Lutaml::UmlRepository::Exporters::Markdown::LinkResolver.new(
      repository.indexes,
    )
  end
  let(:builder) { described_class.new(repository, link_resolver) }
  let(:alpha) { repository.find_class("ModelRoot::PkgA::Alpha") }
  let(:page) { builder.build(alpha, "ModelRoot::PkgA::Alpha") }

  it "links a resolved class type but code-spans a primitive",
     :aggregate_failures do
    # refSame : Beta resolves to ModelRoot::PkgA::Beta -> markdown link
    expect(page).to match(%r{\[Beta\]\(\.\./classes/[^)]+\.md\)})
    # refPrimitive : String stays a plain code span (never a link)
    expect(page).to include("`String`")
    expect(page).not_to include("[String](")
  end
end
