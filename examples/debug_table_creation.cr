#!/usr/bin/env crystal
# Debug table creation

require "../src/crig-sqlite"

puts "=== Debug Table Creation ==="

# Open database with extension
db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
puts "Extension loaded: #{loaded}"

# Check what tables exist
puts "\nTables in database:"
db.query("SELECT name FROM sqlite_master WHERE type='table'") do |rs|
  rs.each do
    puts "  - #{rs.read(String)}"
  end
end

# Try to create a table manually
puts "\nTrying to create table manually..."
begin
  db.exec("CREATE TABLE IF NOT EXISTS articles (id TEXT PRIMARY KEY, title TEXT, content TEXT)")
  puts "  ✅ Table created"
rescue ex
  puts "  ❌ Error: #{ex.message}"
end

# Check tables again
puts "\nTables in database after creation:"
db.query("SELECT name FROM sqlite_master WHERE type='table'") do |rs|
  rs.each do
    puts "  - #{rs.read(String)}"
  end
end

# Try to create vec0 table
puts "\nTrying to create vec0 table..."
begin
  db.exec("CREATE VIRTUAL TABLE IF NOT EXISTS articles_embeddings USING vec0(embedding float[3])")
  puts "  ✅ Vec0 table created"
rescue ex
  puts "  ❌ Error: #{ex.message}"
end

# Check all objects
puts "\nAll objects in database:"
db.query("SELECT type, name FROM sqlite_master ORDER BY type, name") do |rs|
  rs.each do
    type = rs.read(String)
    name = rs.read(String)
    puts "  - #{type}: #{name}"
  end
end

db.close