# What sqlite3/fork_safety does at load, without the rest of the gem.
Process.singleton_class.prepend(Module.new { def _fork = super })
