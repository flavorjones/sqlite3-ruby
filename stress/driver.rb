# usage: ruby stress/driver.rb SCRIPT RUNS PARALLEL [TIMEOUT]
#
# Runs SCRIPT in child processes and reports, for each run, whether it exited
# and how long it took from printing "exiting" to exiting. A hang is reported
# as "hang_without_stdout" or "hang_after_stdout", with the child's output. A
# script that does not sync stdout prints nothing until it exits.
require "open3"
require "rbconfig"

script, runs, parallel, timeout = ARGV[0], Integer(ARGV[1]), Integer(ARGV[2]), Float(ARGV[3] || 60)
clock = -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }

queue = Queue.new
runs.times { queue << _1 }
queue.close
results = Queue.new

parallel.times.map do
  Thread.new do
    while queue.pop
      Open3.popen3(RbConfig.ruby, "--disable-gems", "-Ilib", script) do |stdin, out, err, wait_thr|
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
          Process.kill(:KILL, wait_thr.pid)
          out_reader.join(5)
          err_reader.join(5)
          results << { status:, stdout:, stderr: }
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

puts "#{script} on #{RUBY_DESCRIPTION}"
puts "results: #{all.map { _1[:status] }.tally}"
latencies = all.filter_map { _1[:latency_ms] }.sort
unless latencies.empty?
  puts "exit latency ms: p50 #{latencies[latencies.size / 2]} p99 #{latencies[latencies.size * 99 / 100]} max #{latencies.last}"
end
all.reject { _1[:status] == :ok }.first(5).each do |r|
  puts "--- #{r[:status]}"
  puts "stdout: #{r[:stdout].inspect}"
  puts "stderr: #{r[:stderr][0, 2000]}"
end
exit(all.all? { _1[:status] == :ok })
