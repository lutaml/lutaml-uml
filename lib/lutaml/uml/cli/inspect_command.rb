# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # InspectCommand shows detailed element information.
      class InspectCommand
        include SharedHelpers

        FORMATS = %w[text yaml json].freeze

        # Types tried, in order, for a reference without a type prefix
        AUTO_DETECT_TYPES = %i[package class].freeze

        # Every presenter an inspected element can be shown through. They
        # register with the factory as their files load, which the
        # repository's autoload defers until each is referenced.
        PRESENTERS = %i[
          PackagePresenter ClassPresenter AttributePresenter EnumPresenter
          DataTypePresenter
        ].freeze

        attr_reader :options

        def initialize(options = {})
          @options = options.transform_keys(&:to_sym)
        end

        def self.add_options_to(thor_class)
          thor_class.long_desc <<-DESC
          Display detailed information about a specific element.

          Element format: type:qualified-name
          - package:ModelRoot::Core
          - class:ModelRoot::Core::Building
          - enum:ModelRoot::Core::Types::Status
          - datatype:ModelRoot::Core::Types::Area
          - attribute:ModelRoot::Core::Building::name

          A name without a type prefix is looked up as a package, then as
          a class. Types: #{ResourceRegistry.types.join(', ')}.

          Examples:
            lutaml uml inspect model.lur package:ModelRoot::Core
            lutaml uml inspect model.lur class:ModelRoot::Core::Building
            lutaml uml inspect model.lur ModelRoot::Core::Building
          DESC

          thor_class.option :format, type: :string, default: "text",
                                     desc: "Output format (text|yaml|json)"
        end

        def run(lur_path, element_id)
          guard("Inspect") do
            require_format!(options[:format], FORMATS)
            repository = load_repository(lur_path)
            identifier = ElementIdentifier.parse(element_id)
            found = find_element(repository, identifier)
            unless found
              raise Thor::Error, "Element not found: #{element_id}"
            end

            display(found, repository, identifier)
          end
        end

        private

        # The element a reference names, or nil when no candidate type
        # resolves it
        def find_element(repository, identifier)
          types = identifier.type ? [identifier.type] : AUTO_DETECT_TYPES
          types.each do |type|
            config = ResourceRegistry.config_for(type)
            found = repository.public_send(config[:find_method],
                                           identifier.path)
            return found if found
          end
          nil
        end

        def display(element, repository, identifier)
          presenter = presenter_for(element, repository, identifier)
          if options[:format] == "text"
            puts presenter.to_text
          else
            puts OutputFormatter.format(presenter.to_hash,
                                        format: options[:format])
          end
        end

        def presenter_for(element, repository, identifier)
          PRESENTERS.each do |name|
            Lutaml::UmlRepository::Presenters.const_get(name)
          end
          Lutaml::UmlRepository::Presenters::PresenterFactory
            .create(element, repository, presenter_context(element, identifier))
        end

        # An attribute is presented in the context of the class that owns
        # it, which the attribute itself does not record: the presenter
        # names the class and resolves the attribute's type from there.
        def presenter_context(element, identifier)
          return {} unless element.is_a?(Lutaml::Uml::TopElementAttribute)

          class_qname = identifier.path.rpartition("::").first
          { "class_qname" => class_qname }
        end
      end
    end
  end
end
