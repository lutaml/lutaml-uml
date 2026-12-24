# frozen_string_literal: true

require "parsanol"

module Lutaml
  module Uml
    module HasAttributes
      def update_attributes(attributes = {})
        attributes.to_h.each do |name, value|
          value = value.str if value.is_a?(Parsanol::Slice)
          public_send(:"#{name}=", value)
        end
      end
    end
  end
end
