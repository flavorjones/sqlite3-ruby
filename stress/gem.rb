# The script from IntegrationRactorTestCase#test_exit_while_a_ractor_callback_blocks.
require "sqlite3"
Warning[:experimental] = false
2.times do
  Ractor.new do
    db = SQLite3::Database.new(":memory:")
    db.trace do
      Ractor.main.send(:started)
      sleep
    end
    db.execute("SELECT 1")
  end
end
2.times { Ractor.receive }
print "exiting"
