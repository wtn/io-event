# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"
require "tempfile"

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
		
		it "does not double-enqueue fiber on EPERM for regular files" do
			file = Tempfile.new
			resumes = 0
			
			fiber = Fiber.new do
				result = selector.io_wait(Fiber.current, file, IO::WRITABLE)
				expect(result).to be == IO::WRITABLE
				resumes += 1
			end
			
			fiber.transfer
			selector.select(0)
			
			expect(resumes).to be == 1
			expect(selector).not.to be(:ready?)
		ensure
			file&.close!
		end
	end
end
