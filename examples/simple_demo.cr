#!/usr/bin/env crystal
# Simple demonstration of crig-sqlite working

require "../src/crig-sqlite"

puts "=== Simple Crig-SQLite Demo ==="
puts

# First, let's test basic functionality without vector operations
puts "1. Testing basic SQLite connection..."
db = DB.open("sqlite3::memory:")
puts "   ✅ Connected to SQLite #{db.scalar("SELECT sqlite_version()")}"

puts
puts "2. Testing extension loading..."
loaded = CrigSqlite::Extensions.load_sqlite_vec(db)
if loaded
  puts "   ✅ SQLite Vec extension loaded"

  # Try to use a vector function
  begin
    version = db.scalar("SELECT vector_version()")
    puts "   ✅ Vector version: #{version}"
  rescue ex
    puts "   ⚠️  Could not get vector version: #{ex.message}"
  end
else
  puts "   ⚠️  SQLite Vec extension not loaded"
  puts "   Make sure to:"
  puts "   1. Run: ./scripts/download_sqlite_vec.sh"
  puts "   2. Set: export SQLITE_VEC_PATH=\"./lib/vector.dylib\""
  puts "   3. Use Homebrew SQLite: export LIBRARY_PATH=/opt/homebrew/Cellar/sqlite/3.52.0/lib:\$LIBRARY_PATH"
end

puts
puts "3. Testing embedding serialization..."
embedding = ::Crig::Embedding.new("test embedding", [1.0, 2.0, 3.0, 4.0, 5.0])
serialized = CrigSqlite.serialize_embedding(embedding)
puts "   ✅ Embedding serialized to #{serialized.size} bytes"
puts "   Original vector: #{embedding.vec}"
puts "   Serialized size: #{serialized.size} bytes (expected: #{embedding.vec.size * 4} bytes for Float32)"

puts
puts "4. Testing SQLite filter builder..."
filter1 = CrigSqlite::SqliteSearchFilter.eq("status", JSON::Any.new("active"))
filter2 = CrigSqlite::SqliteSearchFilter.gt("score", JSON::Any.new(0.8))
combined = filter1.and(filter2)

puts "   Filter 1: #{filter1.to_sql}"
puts "   Filter 2: #{filter2.to_sql}"
puts "   Combined: #{combined.to_sql}"
puts "   Parameters: #{combined.params}"

puts
puts "5. Testing column definitions..."
column1 = CrigSqlite::Column.new("id", "TEXT PRIMARY KEY")
column2 = CrigSqlite::Column.new("score", "REAL").indexed
puts "   Column 1: #{column1.name} (#{column1.col_type}) indexed? #{column1.indexed?}"
puts "   Column 2: #{column2.name} (#{column2.col_type}) indexed? #{column2.indexed?}"

puts
puts "6. Testing the open_with_vec helper..."
db2, loaded2 = CrigSqlite::Extensions.open_with_vec(":memory:")
if loaded2
  puts "   ✅ Successfully opened database with vector extension"

  # Try to create a virtual table using vec0
  begin
    db2.exec("CREATE VIRTUAL TABLE IF NOT EXISTS test_embeddings USING vec0(embedding float[5])")
    puts "   ✅ Created virtual vector table"

    # Test inserting a vector
    vec_bytes = CrigSqlite.serialize_embedding(embedding)
    db2.exec("INSERT INTO test_embeddings(rowid, embedding) VALUES (1, ?)", vec_bytes)
    puts "   ✅ Inserted vector into table"

    # Try a simple vector query
    result = db2.scalar("SELECT 1 - vec_distance_cosine(?, embedding) FROM test_embeddings", vec_bytes)
    puts "   ✅ Vector similarity query result: #{result}"
  rescue ex
    puts "   ⚠️  Vector operations failed: #{ex.message}"
  end

  db2.close
else
  puts "   ⚠️  Failed to open database with vector extension"
end

puts
puts "=== Demo Complete ==="
db.close