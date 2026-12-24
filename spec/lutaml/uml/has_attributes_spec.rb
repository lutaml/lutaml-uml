# frozen_string_literal: true

require "spec_helper"

RSpec.describe Lutaml::Uml::HasAttributes do
  let(:host_class) do
    Class.new do
      include Lutaml::Uml::HasAttributes

      attr_accessor :name
    end
  end

  it "unwraps a Parsanol::Slice attribute value" do
    host = host_class.new
    host.update_attributes(name: Parsanol::Slice.new(0, "sample", "sample"))

    expect(host.name).to eq("sample")
  end

  it "assigns plain values unchanged" do
    host = host_class.new
    host.update_attributes(name: "plain")

    expect(host.name).to eq("plain")
  end
end
