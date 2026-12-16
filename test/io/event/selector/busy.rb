# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

if defined?(IO::Event::Selector::URing)
	describe IO::Event::Selector::URing do
		before do
			@loop = Fiber.current
			@selector = subject.new(@loop)
		end
		
		after do
			@selector&.close
		end
		
		attr :loop
		attr :selector
		
		it "handles more concurrent operations than the ring size without spinning" do
			pipes = 140.times.map{IO.pipe}
			completed = 0
			
			fibers = pipes.map do |r, w|
				Fiber.new do
					expect(selector.io_wait(Fiber.current, w, IO::WRITABLE)).to be == IO::WRITABLE
					completed += 1
				end
			end
			
			fibers.each(&:transfer)
			
			20.times do
				selector.select(0.1)
				break if completed == pipes.size
			end
			
			expect(completed).to be == pipes.size
		ensure
			pipes&.each do |r, w|
				r.close unless r.closed?
				w.close unless w.closed?
			end
		end
	end
end
