# frozen_string_literal: true

module ElxApp
  ##
  # Simple Listener mixin
  #
  module Listener
    ##
    # Define a listener instance variable and an on_event method
    #
    def define_event(name)
      define_method("on_#{name}") do |&block|
        variable = "@#{name}_listener"
        instance_variable_set(variable, block)
      end
    end

    ##
    # Define all events from an array
    #
    def define_events
      @events&.each { |name| define_event(name) }
    end
  end
end
