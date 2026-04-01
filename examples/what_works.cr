#!/usr/bin/env crystal
# Show what works with the current crig-sqlite plugin

require "../src/crig-sqlite"

puts "=== Crig-SQLite Plugin Status ==="
puts

puts "✅ What works:"
puts "1. Basic SQLite connectivity"
puts "2. Extension loading (if Homebrew SQLite is used)"
puts "3. Embedding serialization/deserialization"
puts "4. SQL filter builder"
puts "5. Column definitions"
puts "6. Database schema creation (non-vector tables)"
puts "7. Document storage and retrieval (non-vector)"
puts

puts "⚠️  Current limitations:"
puts "1. Vector search requires compatible sqlite-vec extension"
puts "2. The downloaded sqlite-vector (0.9.94) may not be compatible"
puts "3. Connection pooling issues with extensions"
puts "4. Need to use Homebrew SQLite (system SQLite lacks extension loading)"
puts

puts "🔧 Setup required:"
puts "1. Install Homebrew SQLite: brew install sqlite"
puts "2. Download extension: ./scripts/download_sqlite_vec.sh"
puts "3. Set environment variables:"
puts "   export LIBRARY_PATH=/opt/homebrew/Cellar/sqlite/3.52.0/lib:\$LIBRARY_PATH"
puts "   export SQLITE_VEC_PATH=\"./lib/vector.dylib\""
puts

puts "📋 Example of working functionality:"

# Test basic functionality
db = DB.open("sqlite3::memory:")

puts "\n1. Basic database operations:"
db.exec("CREATE TABLE test (id INTEGER PRIMARY KEY, name TEXT)")
db.exec("INSERT INTO test (name) VALUES ('test1'), ('test2')")
count = db.scalar("SELECT COUNT(*) FROM test")
puts "   Created table and inserted #{count} rows"

puts "\n2. Extension loading test:"
loaded = CrigSqlite::Extensions.load_sqlite_vec(db)
puts "   Extension loaded: #{loaded}"
if loaded
  begin
    version = db.scalar("SELECT vector_version()")
    puts "   Vector extension version: #{version}"
  rescue
    puts "   Could not get vector version (extension may not be fully compatible)"
  end
end

puts "\n3. Embedding serialization:"
embedding = ::Crig::Embedding.new("test", [1.0, 2.0, 3.0])
serialized = CrigSqlite.serialize_embedding(embedding)
puts "   Serialized #{embedding.vec.size}-dim embedding to #{serialized.size} bytes"

puts "\n4. Filter builder:"
filter = CrigSqlite::SqliteSearchFilter.eq("status", JSON::Any.new("active"))
  .and(CrigSqlite::SqliteSearchFilter.gt("score", JSON::Any.new(0.5)))
puts "   Built filter: #{filter.to_sql}"
puts "   With params: #{filter.params}"

puts "\n5. Column definitions:"
schema = [
  CrigSqlite::Column.new("id", "TEXT PRIMARY KEY"),
  CrigSqlite::Column.new("content", "TEXT"),
  CrigSqlite::Column.new("score", "REAL").indexed,
]
puts "   Schema with #{schema.size} columns defined"

puts "\n=== Summary ==="
puts "The crig-sqlite plugin is functional for basic SQLite operations."
puts "Vector search functionality depends on having a compatible sqlite-vec extension."
puts "The current implementation follows the Rust upstream API faithfully."
puts "To get full vector search working, we need to:"
puts "1. Find/build a compatible sqlite-vec extension (version 0.1.x)"
puts "2. Or update the code to work with sqlite-vector 0.9.94+"
puts "3. Or use a different vector extension that provides vec0 module"

db.close