#!/usr/bin/env crystal
# Example: Using crig-sqlite with a file database
#
# This demonstrates persistent vector storage using SQLite files.

require "../src/crig-sqlite"

# Define a document type
class Document
  include JSON::Serializable
  include CrigSqlite::SqliteVectorStoreTable

  getter id : String
  getter title : String
  getter content : String
  getter category : String

  def initialize(@id : String, @title : String, @content : String, @category : String)
  end

  def id : String
    @id
  end

  def column_values : Array(Tuple(String, CrigSqlite::ColumnValue))
    [
      {"id", @id.as(CrigSqlite::ColumnValue)},
      {"title", @title.as(CrigSqlite::ColumnValue)},
      {"content", @content.as(CrigSqlite::ColumnValue)},
      {"category", @category.as(CrigSqlite::ColumnValue)},
    ]
  end

  def self.name : String
    "documents"
  end

  def self.schema : Array(CrigSqlite::Column)
    [
      CrigSqlite::Column.new("id", "TEXT PRIMARY KEY"),
      CrigSqlite::Column.new("title", "TEXT"),
      CrigSqlite::Column.new("content", "TEXT"),
      CrigSqlite::Column.new("category", "TEXT"),
    ]
  end

  def self.from_db_row(row : DB::ResultSet) : self
    new(row.read(String), row.read(String), row.read(String), row.read(String))
  end
end

# Simple embedding model
class EmbeddingModel
  include ::Crig::Embeddings::EmbeddingModel

  def max_documents : Int32
    100
  end

  def ndims : Int32
    8
  end

  def embed_texts(texts : Enumerable(String)) : Array(::Crig::Embedding)
    texts.map do |text|
      # Simple hash-based embedding for demo
      vec = Array.new(ndims) do |i|
        ((text.size * (i + 1)) % 10).to_f64 / 10.0
      end
      ::Crig::Embedding.new(text, vec)
    end.to_a
  end
end

puts "=== crig-sqlite File Database Example ==="
puts

# Define database file path
db_path = "vector_store.db"

# Clean up previous run
File.delete(db_path) if File.exists?(db_path)

puts "1. Opening file database: #{db_path}"
# Open with file path instead of ":memory:"
db, loaded = CrigSqlite::Extensions.open_with_vec(db_path)

unless loaded
  puts "   ❌ Failed to load sqlite-vec extension"
  exit 1
end
puts "   ✅ Database opened with extension loaded"
puts "   📁 Database file: #{File.expand_path(db_path)}"

puts
puts "2. Creating vector store..."
model = EmbeddingModel.new
store = CrigSqlite::SqliteVectorStore(EmbeddingModel, Document).new(db, model)
store.create_table(model.ndims)
puts "   ✅ Tables created"

puts
puts "3. Adding documents..."
documents = [
  Document.new("1", "Crystal Programming", "A guide to Crystal language", "programming"),
  Document.new("2", "SQLite Basics", "Introduction to SQLite databases", "database"),
  Document.new("3", "Vector Search", "How vector similarity search works", "ai"),
]

embeddings = model.embed_texts(documents.map(&.content))
store.add_rows(documents.zip(embeddings.map { |e| ::Crig::OneOrMany(::Crig::Embedding).one(e) }))
puts "   ✅ Added #{documents.size} documents"

# Close the database
db.close

puts
puts "4. Database persisted to disk"
puts "   📁 File size: #{File.size(db_path)} bytes"

# Reopen the database to verify persistence
puts
puts "5. Reopening database to verify persistence..."
db2, loaded2 = CrigSqlite::Extensions.open_with_vec(db_path)

unless loaded2
  puts "   ❌ Failed to load extension on reopen"
  exit 1
end

# Query to verify data persisted
count = db2.scalar("SELECT COUNT(*) FROM documents").as(Int64)
puts "   ✅ Found #{count} documents in database"
puts "   ✅ Data persisted successfully!"

# Create a new store instance and search
puts
puts "6. Searching persisted data..."
store2 = CrigSqlite::SqliteVectorStore(EmbeddingModel, Document).new(db2, model)
index = store2.index(model)

request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
  .query("database")
  .samples(2_u64)
  .build

results = index.top_n(request, Document)
puts "   Search results for 'database':"
results.each do |score, id, doc|
  puts "     - #{doc.title} (score: #{score.round(4)})"
end

db2.close

puts
puts "=== Example Complete ==="
puts
puts "Summary:"
puts "  - Database file: #{db_path}"
puts "  - Documents: #{count}"
puts "  - File size: #{File.size(db_path)} bytes"
puts
puts "The database file can be reused across application restarts!"
puts "Delete #{db_path} to clean up."