# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

ClosedSelector = Sus::Shared("closed selector") do
	it "raises IOError when used after close" do
		input, output = IO.pipe
		buffer = IO::Buffer.new(16)
		
		selector.close
		
		expect(selector.wakeup).to be == false
		expect{selector.select(0)}.to raise_exception(IOError)
		expect{selector.io_wait(Fiber.current, input, IO::READABLE)}.to raise_exception(IOError)
		expect{selector.process_wait(Fiber.current, Process.pid, Process::WNOHANG)}.to raise_exception(IOError)
		
		if defined?(IO::Buffer::VERSION) && IO::Buffer::VERSION >= 3
			expect{selector.io_read(Fiber.current, input, buffer, 0, 1)}.to raise_exception(IOError)
			expect{selector.io_write(Fiber.current, output, buffer, 0, 1)}.to raise_exception(IOError)
		else
			expect{selector.io_read(Fiber.current, input, buffer, 1)}.to raise_exception(IOError)
			expect{selector.io_write(Fiber.current, output, buffer, 1)}.to raise_exception(IOError)
		end
		
		if selector.respond_to?(:io_close)
			expect{selector.io_close(input.fileno)}.to raise_exception(IOError)
		end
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
		
		it_behaves_like ClosedSelector
	end
end
