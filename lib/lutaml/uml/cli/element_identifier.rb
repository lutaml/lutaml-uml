# frozen_string_literal: true

module Lutaml
  module Uml
    class Cli
      # ElementIdentifier parses element references
      #
      # Provides a unified syntax for referring to UML elements:
      # - "package:ModelRoot::Core"
      # - "class:ModelRoot::Core::Building"
      # - "attribute:ModelRoot::Core::Building::name"
      #
      # A reference without a type prefix is resolved against every type
      # the caller considers; {#type} is then nil.
      #
      # @example Parse a reference with explicit type
      #   id = ElementIdentifier.parse("class:ModelRoot::Core::Building")
      #   id.type # => :class
      #   id.path # => "ModelRoot::Core::Building"
      #
      # @example Parse a reference without a type prefix
      #   id = ElementIdentifier.parse("Core")
      #   id.type # => nil
      class ElementIdentifier
        # The element type (:class, :package, ...), or nil when the
        # reference carried no type prefix
        #
        # @return [Symbol, nil]
        attr_reader :type

        # The qualified name of the element
        #
        # @return [String]
        attr_reader :path

        # A leading `type:` prefix. A single colon separates the type from
        # the qualified name, while `::` separates the name's own segments —
        # `class:ModelRoot::Core::Building` against `ModelRoot::Core`.
        TYPE_PREFIX = /\A(?<type>[a-z]+):(?!:)(?<path>.+)\z/
        private_constant :TYPE_PREFIX

        # Parse an element reference string
        #
        # @param identifier [String] Element reference in format "type:path"
        #   or just "path"
        # @return [ElementIdentifier] Parsed reference
        # @raise [ArgumentError] If the reference is empty, or its type is
        #   not registered
        def self.parse(identifier)
          if identifier.nil? || identifier.empty?
            raise ArgumentError, "Identifier cannot be nil or empty"
          end

          match = TYPE_PREFIX.match(identifier)
          return new(nil, identifier) unless match

          type = match[:type]
          unless ResourceRegistry.type_registered?(type)
            raise ArgumentError, "Unknown element type: #{type}. " \
                                 "Valid types: " \
                                 "#{ResourceRegistry.types.join(', ')}"
          end

          new(type.to_sym, match[:path])
        end

        # Initialize a reference
        #
        # @param type [Symbol, nil] Element type
        # @param path [String] Element path/name
        def initialize(type, path)
          @type = type
          @path = path
        end

        # Get a human-readable string representation
        #
        # @return [String] String representation
        def to_s
          "#{type}:#{path}"
        end
      end
    end
  end
end
