# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # ResourceRegistry manages element type configurations for CLI
      # commands.
      #
      # This registry is the centralized definition of the UML element
      # types a user may name on the command line, and of the repository
      # lookup that finds one element of that type. It enables extensibility
      # by allowing new element types to be added in one place.
      #
      # @example Get the lookup for a type
      #   config = ResourceRegistry.config_for(:package)
      #   package = repository.public_send(config[:find_method], path)
      #
      # @example List all available types
      #   ResourceRegistry.types # => [:package, :class, :attribute, ...]
      class ResourceRegistry
        # Element type configurations.
        #
        # Each type defines:
        # - find_method: Repository method that finds one element by its
        #   qualified name
        # - description: Human-readable description
        #
        # `Repository#find_class` resolves enumerations and data types by
        # their qualified name as well, so `enum:` and `datatype:` are
        # separate spellings of that lookup.
        TYPES = {
          package: {
            find_method: :find_package,
            description: "Package container",
          },
          class: {
            find_method: :find_class,
            description: "UML Class",
          },
          attribute: {
            find_method: :find_attribute,
            description: "Class attribute",
          },
          enum: {
            find_method: :find_class,
            description: "Enumeration",
          },
          datatype: {
            find_method: :find_class,
            description: "Data type",
          },
        }.freeze

        # Get all registered element types
        #
        # @return [Array<Symbol>] List of type names
        def self.types
          TYPES.keys
        end

        # Get configuration for a specific type
        #
        # @param type [Symbol, String] Element type name
        # @return [Hash, nil] Type configuration or nil if not found
        def self.config_for(type)
          TYPES[type.to_sym]
        end

        # Check if a type is registered
        #
        # @param type [Symbol, String] Element type name
        # @return [Boolean] True if type is registered
        def self.type_registered?(type)
          TYPES.key?(type.to_sym)
        end
      end
    end
  end
end
