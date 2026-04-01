#!/usr/bin/env crystal
# Simple test of vector search functionality

require "sqlite3"
require "../src/crig-sqlite"

puts "=== Simple Vector Search Test ==="

# Open database with extension
puts "1. Loading sqlite-vec extension..."
db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
unless loaded
  puts "   ❌ Failed to load extension"
  exit 1
end
puts "   ✅ Extension loaded"

# Test creating a vec0 virtual table
puts "\n2. Creating vec0 virtual table..."
db.exec("CREATE VIRTUAL TABLE vectors USING vec0(embedding float[3])")
puts "   ✅ Table created"

# Test inserting data
puts "\n3. Inserting test vectors..."
db.exec("INSERT INTO vectors(rowid, embedding) VALUES (1, ?)", Bytes[1.0_f32, 2.0_f32, 3.0_f32])
db.exec("INSERT INTO vectors(rowid, embedding) VALUES (2, ?)", Bytes[4.0_f32, 5.0_f32, 6.0_f32])
db.exec("INSERT INTO vectors(rowid, embedding) VALUES (3, ?)", Bytes[7.0_f32, 8.0_f32, 9.0_f32])
puts "   ✅ 3 vectors inserted"

# Test similarity search
puts "\n4. Testing similarity search..."
query_vector = Bytes[1.1_f32, 2.1_f32, 3.1_f32]

puts "   Query vector: [1.1, 2.1, 3.1]"
puts "\n   Results (sorted by distance):"

# Use KNN search - note: vec_distance_l2 might not work directly, let's try a different approach
begin
  db.query("SELECT rowid, embedding FROM vectors ORDER BY vec_distance_l2(embedding, ?) LIMIT 3", query_vector) do |rs|
    while rs.next
      rowid = rs.read(Int64)
      embedding = rs.read(Bytes)
      # Convert bytes back to floats for display
      floats = Slice.new(embedding.to_unsafe.as(Float32*), 3)
      puts "   - rowid #{rowid}: #{floits.map(&.round(2))}"
    end
  end
  puts "\n✅ Vector search working!"
rescue ex
  puts "   ⚠️  Direct vec_distance_l2 query failed: #{ex.message.try(&.split('\n').first) || ex.class.name}"
  puts "\n   Trying alternative approach..."

  # Try to use the KNN syntax
  db.query("SELECT rowid, embedding FROM vectors WHERE embedding MATCH ? LIMIT 3", query_vector) do |rs|
    while rs.next
      rowid = rs.read(Int64)
      embedding = rs.read(Bytes)
      # Convert bytes back to floats for display
      floats = Slice.new(embedding.to_unsafe.as(Float32*), 3)
      puts "   - rowid #{rowid}: #{floats.map(&.round(2))}"
    end
  end
  puts "\n✅ Vector search working with MATCH syntax!"
end

db.close