# usage: FIRST=plain|callback SECOND=plain|sqlite ruby stress/seq.rb
#   FIRST=plain:     the first Ractor sleeps in Ruby
#   FIRST=callback:  the first Ractor sleeps in an SQLite trace callback
#   SECOND=plain:    the second Ractor does pure-Ruby work
#   SECOND=sqlite:   the second Ractor opens an SQLite database and runs a query
# The second Ractor starts only after the first is asleep. stderr gets a marker at each step.
require "sqlite3"
Warning[:experimental] = false
$stdout.sync = true

Ractor.new(ENV.fetch("FIRST")) do |mode|
  $stderr.write("r0 new\n")
  if mode == "callback"
    db = SQLite3::Database.new(":memory:")
    db.trace do
      Ractor.main.send(:started)
      $stderr.write("r0 asleep\n")
      sleep
    end
    db.execute("SELECT 1")
  else
    Ractor.main.send(:started)
    $stderr.write("r0 asleep\n")
    sleep
  end
end
Ractor.receive
$stderr.write("main received 1\n")
sleep 0.01

Ractor.new(ENV.fetch("SECOND")) do |mode|
  $stderr.write("r1 new\n")
  if mode == "sqlite"
    db = SQLite3::Database.new(":memory:")
    $stderr.write("r1 opened\n")
    db.execute("SELECT 1")
    $stderr.write("r1 executed\n")
  else
    s = 100.times.map { "x#{_1}".encode("utf-8") }.join
    $stderr.write("r1 worked #{s.size}\n")
  end
  Ractor.main.send(:started)
  sleep
end
Ractor.receive
$stderr.write("main received 2\n")
print "exiting"
$stderr.write("main end of script\n")
