# usage: REQUIRE="lib1 lib2" ruby stress/seq2.rb
#
# seq.rb with FIRST=plain SECOND=plain, which hung 11 of 11 times on Ruby 4.0.10 on Windows
# while the same shape without `require "sqlite3"` passed. Neither Ractor uses any library;
# REQUIRE says what the main Ractor loads first.
ENV.fetch("REQUIRE", "").split.each { require _1 }
Warning[:experimental] = false
$stdout.sync = true

Ractor.new do
  $stderr.write("r0 new\n")
  Ractor.main.send(:started)
  $stderr.write("r0 asleep\n")
  sleep
end
Ractor.receive
$stderr.write("main received 1\n")
sleep 0.01

$stderr.write("main creating r1\n")
Ractor.new do
  $stderr.write("r1 new\n")
  Ractor.main.send(:started)
  sleep
end
$stderr.write("main created r1\n")
Ractor.receive
$stderr.write("main received 2\n")
print "exiting"
$stderr.write("main end of script\n")
