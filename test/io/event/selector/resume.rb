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
		
		it "returns ECANCELED on out-of-band resume during io_read" do
			input, output = IO.pipe
			buffer = IO::Buffer.new(64)
			result = :unset
			
			reader = Fiber.new do
				if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
					result = selector.io_read(Fiber.current, input, buffer, 0, 1)
				else
					result = selector.io_read(Fiber.current, input, buffer, 1)
				end
			end
			
			reader.transfer
			selector.select(0)
			reader.transfer
			
			10.times do
				selector.select(0.1)
				break unless reader.alive?
			end
			
			expect(reader).not.to be(:alive?)
			expect(result).to be == -Errno::ECANCELED::Errno
		ensure
			input.close unless input.closed?
			output.close unless output.closed?
		end
		
		it "returns ECANCELED on out-of-band resume during io_write" do
			input, output = IO.pipe
			begin
				chunk = "x" * 4096
				256.times{output.write_nonblock(chunk)}
			rescue IO::WaitWritable
				# Pipe buffer is now full.
			end
			
			buffer = IO::Buffer.for("hello".dup)
			result = :unset
			
			writer = Fiber.new do
				if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
					result = selector.io_write(Fiber.current, output, buffer, 0, buffer.size)
				else
					result = selector.io_write(Fiber.current, output, buffer, buffer.size)
				end
			end
			
			writer.transfer
			selector.select(0)
			writer.transfer
			
			10.times do
				selector.select(0.1)
				break unless writer.alive?
			end
			
			expect(writer).not.to be(:alive?)
			expect(result).to be == -Errno::ECANCELED::Errno
		ensure
			input.close unless input.closed?
			output.close unless output.closed?
		end
	end
end
