# frozen_string_literal: true

require "spec_helper"
require "lutaml/uml_repository"

# The Presenters namespace loads each presenter through an autoload entry.
# An entry has to name the class its file defines, or the class can never
# be reached — and so never registers with the factory. A fresh process is
# the only place where every entry is still unloaded.
RSpec.describe "Lutaml::UmlRepository::Presenters autoload entries" do
  it "name the classes their files define" do
    names = Lutaml::UmlRepository::Presenters.constants.map(&:to_s).sort
    script = <<~RUBY
      require "lutaml/uml"
      require "lutaml/uml_repository"
      #{names.inspect}.each do |name|
        Lutaml::UmlRepository::Presenters.const_get(name)
      end
      puts Lutaml::UmlRepository::Presenters.constants.map(&:to_s).sort
    RUBY

    stdout, stderr, status = run_ruby(script)

    expect(status).to be_success, stderr
    expect(stdout.split).to match_array(names)
  end

  it "let every presenter register with the factory for its element" do
    script = <<~RUBY
      require "lutaml/uml"
      require "lutaml/uml_repository"
      presenters = Lutaml::UmlRepository::Presenters
      presenters.constants(false).each { |name| presenters.const_get(name) }
      puts presenters::PresenterFactory.presenters.keys.map(&:name).sort
    RUBY

    stdout, stderr, status = run_ruby(script)

    expect(status).to be_success, stderr
    expect(stdout.split).to contain_exactly(
      "Lutaml::Uml::DataType", "Lutaml::Uml::Enum", "Lutaml::Uml::Package",
      "Lutaml::Uml::TopElementAttribute", "Lutaml::Uml::UmlClass",
      "Lutaml::Uml::Association"
    )
  end
end
