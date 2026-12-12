# frozen_string_literal: true

# The model behind spec/fixtures/cli_model.lur — the LUR package the CLI
# specs run against. The package is committed so the CLI is exercised on a
# real on-disk artifact. Regenerate it after a LUR format change with:
#
#   bundle exec ruby -I lib -I spec -r rspec -r spec_helper \
#     -e 'CliModelFixture.write!(CliModelFixture::LUR_PATH)'
#
# Shape — the counts and the output the CLI specs pin follow it:
# - ModelRoot
#   - Core          (classes Building, Address; diagram "Core Overview")
#     - Types       (enum Status; data type Area)
#   - Extended      (class Park)
# - one document-level association, Building owns Address
# - Building#manager is typed `Employee`, which the model does not define,
#   so validation reports exactly one error and one external reference.
module CliModelFixture
  LUR_PATH = File.expand_path("../fixtures/cli_model.lur", __dir__)

  module_function

  def build_document
    Lutaml::Uml::Document.new(name: "CliModel").tap do |document|
      document.packages = [core_package, extended_package]
      document.associations = [build_association]
    end
  end

  def build_repository
    Lutaml::UmlRepository::Repository.new(document: build_document)
  end

  def build_metadata
    Lutaml::UmlRepository::PackageMetadata.new(
      name: "CliModel",
      version: "1.0",
      publisher: "lutaml-uml",
      license: "MIT",
      description: "Fixture model for the lutaml uml CLI specs",
      keywords: "fixture, cli",
      serialization_format: "yaml",
    ).tap do |metadata|
      metadata.authors = ["Lutaml Spec Author"]
    end
  end

  def write!(path = LUR_PATH)
    build_repository.export_to_package(path, metadata: build_metadata)
    path
  end

  def core_package
    Lutaml::Uml::Package.new(name: "Core", xmi_id: "pkg_core").tap do |core|
      core.classes = [building_class, address_class]
      core.packages = [types_package]
      core.diagrams = [core_diagram]
    end
  end

  def extended_package
    Lutaml::Uml::Package.new(name: "Extended",
                             xmi_id: "pkg_ext").tap do |extended|
      extended.classes = [
        Lutaml::Uml::UmlClass.new(name: "Park", xmi_id: "cls_park",
                                  stereotype: ["featureType"]),
      ]
    end
  end

  def types_package
    Lutaml::Uml::Package.new(name: "Types", xmi_id: "pkg_types").tap do |types|
      types.enums = [
        Lutaml::Uml::Enum.new(name: "Status",
                              xmi_id: "enum_status").tap do |status|
          status.values = [
            Lutaml::Uml::Value.new(name: "active"),
            Lutaml::Uml::Value.new(name: "inactive", definition: "Retired"),
          ]
        end,
      ]
      types.data_types = [
        Lutaml::Uml::DataType.new(name: "Area", xmi_id: "dt_area").tap do |area|
          area.attributes = [attribute("value", "Float",
                                       xmi_id: "attr_area_value")]
        end,
      ]
    end
  end

  def building_class
    Lutaml::Uml::UmlClass.new(
      name: "Building", xmi_id: "cls_building", stereotype: ["entity"],
    ).tap do |building|
      building.definition = "A physical building"
      building.attributes = [
        attribute("name", "String", xmi_id: "attr_name", visibility: "private"),
        attribute("address", "Address", xmi_id: "attr_address"),
        attribute("manager", "Employee", xmi_id: "attr_manager"),
      ]
      building.operations = [
        Lutaml::Uml::Operation.new(name: "floorArea", xmi_id: "op_floor_area",
                                   return_type: "Area").tap do |operation|
          operation.owned_parameter = [
            Lutaml::Uml::OperationParameter.new(name: "unit", type: "String"),
          ]
        end,
      ]
    end
  end

  def address_class
    Lutaml::Uml::UmlClass.new(name: "Address",
                              xmi_id: "cls_address").tap do |address|
      address.attributes = [
        attribute("street", "String", xmi_id: "attr_street"),
        attribute("owner", "Building", xmi_id: "attr_owner"),
      ]
    end
  end

  def build_association
    Lutaml::Uml::Association.new(name: "owns",
                                 xmi_id: "assoc_owns").tap do |association|
      association.owner_end = "Building"
      association.member_end = "Address"
    end
  end

  def core_diagram
    Lutaml::Uml::Diagram.new(
      name: "Core Overview", xmi_id: "diag_core", diagram_type: "Logical",
    ).tap do |diagram|
      diagram.package_id = "pkg_core"
      diagram.package_name = "Core"
      diagram.diagram_objects = [
        diagram_object("do_building", "cls_building"),
        diagram_object("do_address", "cls_address"),
      ]
      link = Lutaml::Uml::DiagramLink.new
      link.connector_xmi_id = "assoc_owns"
      diagram.diagram_links = [link]
    end
  end

  def diagram_object(id, object_xmi_id)
    Lutaml::Uml::DiagramObject.new(
      diagram_object_id: id, object_xmi_id: object_xmi_id,
      left: 10, top: 10, right: 110, bottom: 90
    )
  end

  def attribute(name, type, xmi_id: nil, visibility: "public")
    Lutaml::Uml::TopElementAttribute.new(
      name: name, type: type, xmi_id: xmi_id, visibility: visibility,
    )
  end
end
