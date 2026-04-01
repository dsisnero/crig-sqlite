#!/usr/bin/env crystal
# Check what vector functions are available

require "../src/crig-sqlite"

puts "=== Checking SQLite Vector Functions ==="
puts

db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
unless loaded
  puts "❌ SQLite Vec extension not loaded"
  exit 1
end

puts "✅ SQLite Vec extension loaded"
puts

# List all available functions
puts "Available vector functions:"
functions = [
  "vector_version",
  "vec0",
  "vec_distance_cosine",
  "vec_distance_l2",
  "vec_distance_l1",
  "vec_inner_product",
]

functions.each do |func|
  begin
    result = db.scalar("SELECT #{func}()")
    puts "  ✅ #{func}() = #{result}"
  rescue ex : SQLite3::Exception
    if ex.message.try(&.includes?("no such function"))
      puts "  ❌ #{func}() - not available"
    else
      puts "  ⚠️  #{func}() - error: #{ex.message}"
    end
  rescue ex
    puts "  ⚠️  #{func}() - error: #{ex.message}"
  end
end

puts
puts "Trying to list all loaded extensions..."
begin
  # SQLite doesn't have a standard way to list loaded extensions
  # But we can check the sqlite_master table for virtual tables
  puts "Virtual tables in database:"
  db.query("SELECT name, sql FROM sqlite_master WHERE type='table' AND sql LIKE '%VIRTUAL%'") do |rs|
    rs.each do
      name = rs.read(String)
      sql = rs.read(String)
      puts "  #{name}: #{sql[0..100]}..."
    end
  end
rescue ex
  puts "  Error: #{ex.message}"
end

puts
puts "Testing vec0 module directly..."
begin
  # Try the exact syntax from the Rust code
  db.exec("CREATE VIRTUAL TABLE test_vec USING vec0(embedding float[3])")
  puts "✅ Successfully created vec0 virtual table"

  # Test with a simple vector
  vec = Bytes[0, 0, 128, 63, 0, 0, 0, 64, 0, 0, 64, 64]  # [1.0, 2.0, 3.0] as Float32
  db.exec("INSERT INTO test_vec(rowid, embedding) VALUES (1, ?)", vec)

  # Query it back
  db.query("SELECT embedding FROM test_vec WHERE rowid = 1") do |rs|
    rs.each do
      blob = rs.read(Bytes)
      puts "✅ Retrieved vector: #{blob.size} bytes"
    end
  end

  db.exec("DROP TABLE test_vec")
rescue ex : SQLite3::Exception
  puts "❌ Failed to use vec0: #{ex.message}"
  puts "Full error: #{ex.inspect_with_backtrace}" if ENV["DEBUG"]?
rescue ex
  puts "❌ Error: #{ex.message}"
end

puts
puts "=== Checking Complete ==="
db.close