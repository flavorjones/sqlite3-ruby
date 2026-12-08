# usage: ruby stress/driver.rb SCRIPT RUNS PARALLEL [TIMEOUT]
#
# Runs SCRIPT in child processes and reports, for each run, whether it exited
# and how long it took from printing "exiting" to exiting. A hang is reported
# as "hang_without_stdout" or "hang_after_stdout", with the child's output. A
# script that does not sync stdout prints nothing until it exits.
# MAX_HANGS stops the runs early once that many children have hung.
require "open3"
require "rbconfig"

script, runs, parallel, timeout = ARGV[0], Integer(ARGV[1]), Integer(ARGV[2]), Float(ARGV[3] || 60)
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }
# TARGET_RUBY runs the children with another Ruby, such as a freshly built miniruby, with TARGET_RUBY_ARGS.
child_command = ENV["TARGET_RUBY"] ? [ENV["TARGET_RUBY"], *ENV.fetch("TARGET_RUBY_ARGS", "").split] : [RbConfig.ruby, "--disable-gems", "-Ilib"]

# With HANG_DEBUGGER=gdb, attach gdb to a hung child and return every thread's backtrace.
def dump_stacks(pid)
  return nil unless ENV["HANG_DEBUGGER"] == "gdb"
  out, _status = Open3.capture2e("gdb", "-p", pid.to_s, "-batch", "-nx",
    "-ex", "set pagination off", "-ex", "info threads", "-ex", "thread apply all bt 40")
  out
rescue SystemCallError => e
  "gdb failed: #{e.message}"
end

max_hangs = Integer(ENV.fetch("MAX_HANGS", runs))
hangs = 0
hangs_lock = Mutex.new

queue = Queue.new
runs.times { queue << _1 }
queue.close
results = Queue.new

parallel.times.map do
  Thread.new do
    while hangs_lock.synchronize { hangs < max_hangs } && queue.pop
      Open3.popen3(*child_command, script) do |stdin, out, err, wait_thr|
        stdin.close
        stdout = +""
        stderr = +""
        printed_at = nil
        out_reader = Thread.new do
          while (chunk = (out.readpartial(64) rescue nil))
            stdout << chunk
            printed_at ||= clock.call if stdout.include?("exiting")
          end
        end
        err_reader = Thread.new do
          while (chunk = (err.readpartial(4096) rescue nil))
            stderr << chunk
          end
        end

        if wait_thr.join(timeout)
          exited_at = clock.call
          out_reader.join
          err_reader.join
          status = wait_thr.value.success? && stdout == "exiting" ? :ok : :failed
          results << { status:, latency_ms: printed_at && ((exited_at - printed_at) * 1000).round, stdout:, stderr: }
        else
          status = printed_at ? :hang_after_stdout : :hang_without_stdout
          stacks = dump_stacks(wait_thr.pid)
          Process.kill(:KILL, wait_thr.pid)
          out_reader.join(5)
          err_reader.join(5)
          results << { status:, stdout:, stderr:, stacks: }
          hangs_lock.synchronize { hangs += 1 }
        end
      end
    end
  end
end.each(&:join)

results.close
all = []
while (r = results.pop)
  all << r
end

puts "#{script} on #{ENV["TARGET_RUBY"] ? `#{ENV["TARGET_RUBY"]} -v`.strip : RUBY_DESCRIPTION}"
puts "results: #{all.map { _1[:status] }.tally} (#{all.size} of #{runs} runs#{", stopped at MAX_HANGS" if hangs >= max_hangs})"
latencies = all.filter_map { _1[:latency_ms] }.sort
unless latencies.empty?
  puts "exit latency ms: p50 #{latencies[latencies.size / 2]} p99 #{latencies[latencies.size * 99 / 100]} max #{latencies.last}"
end
all.reject { _1[:status] == :ok }.first(5).each do |r|
  puts "--- #{r[:status]}"
  puts "stdout: #{r[:stdout].inspect}"
  puts "stderr: #{r[:stderr][0, 2000]}"
  puts "stacks:\n#{r[:stacks]}" if r[:stacks]
end
exit(all.all? { _1[:status] == :ok })
