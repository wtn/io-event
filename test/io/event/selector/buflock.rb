# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

BufferLock = Sus::Shared("buffer lock") do
	it "locks an unlocked buffer during io_read and unlocks after completion" do
		skip "Single-transfer io_read does not suspend" if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
		
		input, output = IO.pipe
		buffer = IO::Buffer.new(64)
		result = nil
		
		reader = Fiber.new do
			result = selector.io_read(Fiber.current, input, buffer, 1)
		end
		
		reader.transfer
		expect(reader).to be(:alive?)
		expect(buffer).to be(:locked?)
		expect{buffer.free}.to raise_exception(IO::Buffer::LockedError)
		expect{buffer.resize(128)}.to raise_exception(IO::Buffer::LockedError)
		
		output.write("a")
		selector.select(0.5) while reader.alive?
		
		expect(result).to be == 1
		expect(buffer).not.to be(:locked?)
		buffer.free
	ensure
		input.close unless input.closed?
		output.close unless output.closed?
	end
	
	it "locks an unlocked buffer during io_write and unlocks after completion" do
		skip "Single-transfer io_write does not suspend" if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
		
		input, output = IO.pipe
		begin
			chunk = "x" * 4096
			256.times{output.write_nonblock(chunk)}
		rescue IO::WaitWritable
			# Pipe buffer is now full.
		end
		
		buffer = IO::Buffer.for("hello".dup)
		result = nil
		
		writer = Fiber.new do
			result = selector.io_write(Fiber.current, output, buffer, buffer.size)
		end
		
		writer.transfer
		expect(writer).to be(:alive?)
		expect(buffer).to be(:locked?)
		expect{buffer.free}.to raise_exception(IO::Buffer::LockedError)
		
		input.read_nonblock(65536)
		selector.select(0.5) while writer.alive?
		
		expect(result).to be == buffer.size
		expect(buffer).not.to be(:locked?)
		buffer.free
	ensure
		input.close unless input.closed?
		output.close unless output.closed?
	end
	
	it "works when the caller already holds the buffer lock" do
		skip "Single-transfer io_read does not use compatible arity" if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
		
		input, output = IO.pipe
		buffer = IO::Buffer.new(64)
		result = nil
		still_locked = nil
		
		reader = Fiber.new do
			buffer.locked do
				result = selector.io_read(Fiber.current, input, buffer, 4)
				still_locked = buffer.locked?
			end
		end
		
		reader.transfer
		output.write("test")
		selector.select(0.5) while reader.alive?
		
		expect(result).to be == 4
		expect(still_locked).to be == true
		expect(buffer).not.to be(:locked?)
	ensure
		input.close unless input.closed?
		output.close unless output.closed?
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
		
		it_behaves_like BufferLock
	end
end
