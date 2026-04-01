#!/usr/bin/env crystal
# Test sqlite-vec functions

require "../src/crig-sqlite"

puts "=== Testing SQLite Vec Functions ==="

# Open database with extension
db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
puts "Extension loaded: #{loaded}"

# Try to list available functions
puts "\nTrying to list functions..."

# Try different vec functions
functions_to_test = [
  "vec_distance_l2",
  "vec_distance_cosine",
  "vec_distance_l1",
  "vec_distance_hamming",
  "vec_add",
  "vec_sub",
  "vec_slice",
  "vec_normalize",
  "vec_quantize_int8",
  "vec_quantize_binary",
  "vec_f32",
  "vec_bit",
  "vec_type",
  "vec_to_json",
  "vec_length",
  "vec_npy_file",
  "vec_static_blob_from_raw",
]

functions_to_test.each do |func|
  begin
    # Try a simple call
    if func.includes?("distance")
      # Distance functions need two vectors
      result = db.scalar("SELECT #{func}(blob(?), blob(?))", Bytes[1.0_f32, 2.0_f32, 3.0_f32], Bytes[4.0_f32, 5.0_f32, 6.0_f32])
    elsif func == "vec_length"
      # Length function needs one vector
      result = db.scalar("SELECT #{func}(blob(?))", Bytes[1.0_f32, 2.0_f32, 3.0_f32])
    else
      # Try a simple call
      result = db.scalar("SELECT #{func}()")
    end
    puts "✅ #{func}: available"
  rescue ex
    puts "❌ #{func}: #{ex.message.try(&.split('\n').first) || ex.class.name}"
  end
end

# Try to create a vec0 virtual table
puts "\nTrying to create vec0 virtual table..."
begin
  db.exec("CREATE VIRTUAL TABLE test_vec USING vec0(embedding float[3])")
  puts "✅ vec0 virtual table created successfully!"
  db.exec("DROP TABLE test_vec")
rescue ex
  puts "❌ Failed to create vec0 virtual table: #{ex.message.try(&.split('\n').first) || ex.class.name}"
end

db.close