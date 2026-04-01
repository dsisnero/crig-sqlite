#!/usr/bin/env crystal
# Test different module names

require "../src/crig-sqlite"

puts "=== Testing SQLite Vector Module Names ==="
puts

db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
unless loaded
  puts "❌ SQLite Vec extension not loaded"
  exit 1
end

puts "✅ SQLite Vec extension loaded"
puts

# Try different module names
module_names = ["vec0", "vector0", "vector", "vec", "vss0", "vss"]

module_names.each do |module_name|
  puts "Trying module: #{module_name}"
  begin
    db.exec("CREATE VIRTUAL TABLE test_#{module_name} USING #{module_name}(embedding float[3])")
    puts "  ✅ Success! Module '#{module_name}' works"
    db.exec("DROP TABLE test_#{module_name}")
  rescue ex : SQLite3::Exception
    if ex.message.try(&.includes?("no such module"))
      puts "  ❌ Module '#{module_name}' not found"
    else
      puts "  ⚠️  Error with '#{module_name}': #{ex.message}"
    end
  rescue ex
    puts "  ⚠️  Error with '#{module_name}': #{ex.message}"
  end
end

puts
puts "Checking what functions are exported..."
# Try to call functions with different prefixes
prefixes = ["vec_", "vector_", "vss_"]

prefixes.each do |prefix|
  functions = ["version", "distance_cosine", "distance_l2", "distance_l1", "inner_product"]
  functions.each do |func|
    func_name = "#{prefix}#{func}"
    begin
      result = db.scalar("SELECT #{func_name}()")
      puts "  ✅ #{func_name}() = #{result}"
    rescue ex : SQLite3::Exception
      # Ignore - function doesn't exist
    rescue ex
      puts "  ⚠️  #{func_name}() - error: #{ex.message}"
    end
  end
end

puts
puts "=== Module Test Complete ==="
db.close