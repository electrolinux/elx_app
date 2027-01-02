# frozen_string_literal: true

# Copyright (c) 2027, didier Belot :)

module ElxApp
  module CreateAppTypes
    CHOICES = {
      "single file application" => "single_file",
      "exe + lib folder application" => "exe_lib",
      "basic gem (using bundler)" => "gem"
    }.freeze
    VALUES = CHOICES.values.freeze
    DEFAULT = "exe_lib"
  end
end
