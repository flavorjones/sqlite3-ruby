# usage: WAIT=sleep|receive ruby stress/gc_sleep.rb
#
# A GC needs a VM barrier. On Ruby 4.0 on Windows, a Ractor blocked in `sleep` never joins it.
Warning[:experimental] = false
$stdout.sync = true

Ractor.new(ENV.fetch("WAIT", "sleep")) do |wait|
  Ractor.main.send(:started)
  wait == "sleep" ? sleep : Ractor.receive
end
Ractor.receive
sleep 0.1
$stderr.write("main GC.start\n")
GC.start
$stderr.write("main GC done\n")
print "exiting"
exit!(0)
