# usage: SHAPE=concurrent|seq MODE=protected|c|ruby ruby -Istress/repro_ext stress/c.rb
#
# gem.rb's shape, without SQLite: a Ractor tells the main Ractor it started and then sleeps
#   MODE=protected: inside a proc called from C under rb_protect, as sqlite3-ruby's callbacks are
#   MODE=c:         inside a proc called from C without rb_protect
#   MODE=ruby:      in plain Ruby
#   SHAPE=concurrent: start both Ractors at once, as gem.rb does
#   SHAPE=seq:        start the second Ractor after the first is asleep
# stderr gets a marker at each step; stdout is unbuffered.
require "repro"
Warning[:experimental] = false
$stdout.sync = true

def start(n, mode)
  Ractor.new(n, mode) do |n, mode|
    $stderr.write("r#{n} new\n")
    body = proc do
      Ractor.main.send(:started)
      $stderr.write("r#{n} asleep\n")
      sleep
    end
    case mode
    when "protected" then Repro.protected_call(body)
    when "c" then Repro.plain_call(body)
    else body.call
    end
  end
end

mode = ENV.fetch("MODE")
if ENV.fetch("SHAPE") == "seq"
  start(0, mode)
  Ractor.receive
  $stderr.write("main received 1\n")
  sleep 0.01
  start(1, mode)
  Ractor.receive
else
  2.times { start(_1, mode) }
  2.times { Ractor.receive }
end
$stderr.write("main received 2\n")
print "exiting"
$stderr.write("main end of script\n")
