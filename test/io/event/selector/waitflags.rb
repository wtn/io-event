# frozen_string_literal: true

# Released under the MIT License.
# Copyright, 2026, by Samuel Williams.

require "io/event"
require "io/event/selector"

ProcessWaitFlags = Sus::Shared("process_wait flags") do
	it "honors WNOHANG without blocking" do
		pid = Process.spawn("sleep 10")
		
		expect do
			result = selector.process_wait(Fiber.current, pid, Process::WNOHANG)
			expect(result).to be_nil
		end.to have_duration(be < 0.5)
	ensure
		if pid
			Process.kill(:KILL, pid) rescue nil
			Process.wait(pid) rescue nil
		end
	end
	
	it "honors WUNTRACED for stopped children" do
		pid = Process.spawn("sleep 10")
		result = nil
		
		stopper = Thread.new do
			sleep 0.02
			Process.kill(:STOP, pid)
		end
		
		fiber = Fiber.new do
			result = selector.process_wait(Fiber.current, pid, Process::WUNTRACED)
		end
		
		fiber.transfer
		
		10.times do
			break unless fiber.alive?
			selector.select(0.1)
		end
		
		expect(fiber).not.to be(:alive?)
		expect(result).to be(:stopped?)
	ensure
		stopper&.join
		if pid
			Process.kill(:KILL, pid) rescue nil
			Process.wait(pid) rescue nil
		end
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
		
		it_behaves_like ProcessWaitFlags
	end
end
