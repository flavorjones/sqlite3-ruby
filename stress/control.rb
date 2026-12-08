# gem.rb without SQLite: the Ractors sleep in plain sleep.
Warning[:experimental] = false
2.times do
  Ractor.new do
    Ractor.main.send(:started)
    sleep
  end
end
2.times { Ractor.receive }
print "exiting"
