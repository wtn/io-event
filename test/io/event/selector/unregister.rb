# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

if defined?(IO::Event::Selector::EPoll)
	describe IO::Event::Selector::EPoll do
		before do
			@loop = Fiber.current
			@selector = subject.new(@loop)
		end
		
		after do
			@selector&.close
		end
		
		attr :loop
		attr :selector
		
		it "unregisters descriptor from epoll when waiter is cancelled" do
			input, output = IO.pipe
			
			waiter = Fiber.new do
				selector.io_wait(Fiber.current, input, IO::READABLE)
			rescue Interrupt
				# Cancelled.
			end
			
			waiter.transfer
			waiter.raise(Interrupt)
			expect(waiter).not.to be(:alive?)
			
			output.write("x")
			expect(selector.select(0)).to be == 0
		ensure
			input.close unless input.closed?
			output.close unless output.closed?
		end
		
		it "re-registers after IO#reopen on the same descriptor number" do
			r1, w1 = IO.pipe
			r2, w2 = IO.pipe
			
			events = []
			fiber = Fiber.new do
				w1.write("a")
				expect(selector.io_wait(Fiber.current, r1, IO::READABLE)).to be == IO::READABLE
				events << :first
				
				r1.reopen(r2)
				w2.write("b")
				expect(selector.io_wait(Fiber.current, r1, IO::READABLE)).to be == IO::READABLE
				events << :second
			end
			
			fiber.transfer
			selector.select(0.5)
			selector.select(0.5)
			
			expect(events).to be == [:first, :second]
		ensure
			[r1, w1, r2, w2].each{|io| io.close unless io.closed?}
		end
	end
end
