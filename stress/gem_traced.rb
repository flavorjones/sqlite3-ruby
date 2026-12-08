# gem.rb with progress markers on stderr, and stdout unbuffered, so a hang shows its last step.
require "sqlite3"
Warning[:experimental] = false
$stdout.sync = true
2.times do |i|
  Ractor.new(i) do |n|
    $stderr.write("r#{n} new\n")
    db = SQLite3::Database.new(":memory:")
    $stderr.write("r#{n} opened\n")
    db.trace do
      $stderr.write("r#{n} callback\n")
      Ractor.main.send(:started)
      $stderr.write("r#{n} sent\n")
      sleep
    end
    $stderr.write("r#{n} trace set\n")
    db.execute("SELECT 1")
  end
end
2.times { |i| Ractor.receive; $stderr.write("main received #{i + 1}\n") }
print "exiting"
$stderr.write("main end of script\n")
