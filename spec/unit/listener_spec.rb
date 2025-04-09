# frozen_string_literal: true

require "elx_app/listener"

RSpec.describe ElxApp::Listener do
  describe "extend" do
    it "listen to defined event" do
      class Ev
        extend ElxApp::Listener
        define_event("show")
        def show(name)
          @show_listener.call(self, name) if @show_listener
        end
      end
      showed = ""
      ev = Ev.new
      ev.on_show { |o, name| showed = "#{o.class}::#{name}" }
      ev.show("Testing")
      expect(showed).to eq "Ev::Testing"
    end

    it "listen to defined events" do
      class Ev
        extend ElxApp::Listener
        @events = %w[before_create after_restore]
        define_events
        def create(name)
          @before_create_listener.call(self, name) if @before_create_listener
        end

        def restore(name)
          @after_restore_listener.call(self, name) if @after_restore_listener
        end
      end
      created = ""
      restored = ""
      ev = Ev.new
      ev.on_before_create { |o, name| created = "#{o.class}::#{name}" }
      ev.on_after_restore { |o, name| restored = "#{o.class}::#{name}" }
      ev.create "Created!"
      ev.restore "Restored!"
      expect(created).to eq "Ev::Created!"
      expect(restored).to eq "Ev::Restored!"
    end

    it "raise if listener raise" do
      class Ev
        extend ElxApp::Listener
        define_event("show")
        def show(name)
          @show_listener.call(self, name) if @show_listener
        end
      end
      demo = Ev.new
      demo.on_show { |_o, _name| raise "OOPS!" }
      expect { demo.show("test") }.to raise_error(StandardError)
    end
  end
end
