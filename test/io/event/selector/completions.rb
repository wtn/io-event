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
		
		it "handles nested select during completion dispatch without double-processing" do
			r1, w1 = IO.pipe
			r2, w2 = IO.pipe
			w1.write("1")
			w2.write("2")
			
			counts = [0, 0]
			
			f1 = Fiber.new do
				selector.io_wait(Fiber.current, r1, IO::READABLE)
				counts[0] += 1
				selector.select(0)
			end
			
			f2 = Fiber.new do
				selector.io_wait(Fiber.current, r2, IO::READABLE)
				counts[1] += 1
			end
			
			f1.transfer
			f2.transfer
			
			selector.select(0.5)
			
			expect(counts).to be == [1, 1]
			expect(selector.select(0)).to be == 0
		ensure
			[r1, w1, r2, w2].each{|io| io.close unless io.closed?}
		end
		
		it "does not crash when closed from a resumed fiber during completion dispatch" do
			r1, w1 = IO.pipe
			r2, w2 = IO.pipe
			w1.write("1")
			w2.write("2")
			
			closed_inside = false
			f1 = Fiber.new do
				selector.io_wait(Fiber.current, r1, IO::READABLE)
				selector.close
				closed_inside = true
			end
			
			f2 = Fiber.new do
				selector.io_wait(Fiber.current, r2, IO::READABLE)
			end
			
			f1.transfer
			f2.transfer
			
			expect{selector.select(0.5)}.not.to raise_exception
			expect(closed_inside).to be == true
			expect(selector).to be(:closed?)
		ensure
			[r1, w1, r2, w2].each{|io| io.close unless io.closed?}
		end
	end
end
