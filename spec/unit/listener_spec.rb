# frozen_string_literal: true

require "elx_app/listener"

class EvSimple
  extend ElxApp::Listener
  define_event("show")
  def show(name)
    @show_listener.call(self, name) if @show_listener
  end
end

class EvMulti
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

RSpec.describe ElxApp::Listener do
  describe "extend" do
    let(:evs) { EvSimple.new }
    let(:demo) { EvSimple.new }
    let(:evm) { EvMulti.new }

    it "listen to defined event" do
      showed = ""
      evs.on_show { |o, name| showed = "#{o.class}::#{name}" }
      evs.show("Testing")
      expect(showed).to eq "EvSimple::Testing"
    end

    it "listen to defined events" do
      created = ""
      restored = ""
      evm.on_before_create { |o, name| created = "#{o.class}::#{name}" }
      evm.on_after_restore { |o, name| restored = "#{o.class}::#{name}" }
      evm.create "Created!"
      evm.restore "Restored!"
      expect(created).to eq "EvMulti::Created!"
      expect(restored).to eq "EvMulti::Restored!"
    end

    it "raise if listener raise" do
      demo.on_show { |_o, _name| raise "OOPS!" }
      expect { demo.show("test") }.to raise_error(StandardError)
    end
  end
end
