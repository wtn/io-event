# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

TimeoutEdgeCases = Sus::Shared("timeout edge cases") do
	it "treats negative durations as non-blocking" do
		expect(selector.select(-1)).to be == 0
		expect(selector.select(-0.5)).to be == 0
	end
	
	it "rejects NaN durations" do
		expect{selector.select(Float::NAN)}.to raise_exception(ArgumentError)
	end
	
	it "handles Float::INFINITY and large durations without overflowing" do
		[Float::INFINITY, 30 * 86400, 0.9999999999999999].each do |duration|
			thread = Thread.new do
				sleep 0.01
				selector.wakeup
			end
			
			expect do
				selector.select(duration)
			end.to have_duration(be < 1.0)
		ensure
			thread&.join
		end
	end
	
	it "waits on sub-millisecond durations" do
		selector.select(0.0005)
		expect(selector.idle_duration).to be > 0.0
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
		
		it_behaves_like TimeoutEdgeCases
	end
end
