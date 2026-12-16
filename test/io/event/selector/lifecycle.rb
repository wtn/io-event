# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

SelectorLifecycle = Sus::Shared("selector lifecycle") do
	it "rejects double initialization and copying" do
		expect{selector.send(:initialize, Fiber.current)}.to raise_exception(RuntimeError)
		expect{selector.dup}.to raise_exception(TypeError)
		expect{selector.clone}.to raise_exception(TypeError)
	end
	
	it "initializes idle_duration to zero on allocate" do
		expect(subject.allocate.idle_duration).to be == 0.0
	end
end

[:EPoll, :URing].each do |name|
	next unless IO::Event::Selector.const_defined?(name, false)
	klass = IO::Event::Selector.const_get(name, false)
	
	describe(klass, unique: name) do
		before do
			@loop = Fiber.current
			@selector = subject.new(@loop)
		end
		
		after do
			@selector&.close
		end
		
		attr :loop
		attr :selector
		
		it_behaves_like SelectorLifecycle
	end
end
