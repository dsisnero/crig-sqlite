#!/usr/bin/env crystal
# Complete working example of crig-sqlite with vector search

require "../src/crig-sqlite"

puts "=== Complete Crig-SQLite Working Example ==="
puts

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

  # SqliteVectorStoreTable instance methods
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

  # SqliteVectorStoreTable class methods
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
    id = row.read(String)
    title = row.read(String)
    content = row.read(String)
    category = row.read(String)
    new(id, title, content, category)
  end
end

# Simple embedding model for demonstration
class DemoEmbeddingModel
  include ::Crig::Embeddings::EmbeddingModel

  def max_documents : Int32
    100
  end

  def ndims : Int32
    4  # Small dimension for testing
  end

  def embed_texts(texts : Enumerable(String)) : Array(::Crig::Embedding)
    # Create simple deterministic embeddings
    texts.map_with_index do |text, i|
      # Create embedding based on text content
      vec = Array.new(ndims) do |j|
        # Simple hash-based embedding
        hash_val = (text.size + i + j) % 10
        hash_val.to_f32 / 10.0
      end
      ::Crig::Embedding.new(text, vec)
    end.to_a
  end
end

begin
  puts "1. Opening database with SQLite Vec extension..."
  db, extension_loaded = CrigSqlite::Extensions.open_with_vec(":memory:")

  unless extension_loaded
    puts "   ❌ Failed to load SQLite Vec extension"
    puts "   Please ensure vec0.dylib is in the lib/ directory"
    puts "   Run: ./scripts/compile_sqlite_vec.sh"
    exit 1
  end
  puts "   ✅ Extension loaded successfully"

  puts "\n2. Creating embedding model and vector store..."
  model = DemoEmbeddingModel.new
  store = CrigSqlite::SqliteVectorStore(DemoEmbeddingModel, Document).new(db, model)

  puts "\n3. Creating tables with #{model.ndims} dimensions..."
  store.create_table(model.ndims)
  puts "   ✅ Tables created"

  puts "\n4. Adding sample documents..."
  documents = [
    Document.new("doc1", "AI Research",
      "Recent breakthroughs in artificial intelligence research.", "technology"),
    Document.new("doc2", "Machine Learning Tutorial",
      "A beginner's guide to machine learning algorithms.", "education"),
    Document.new("doc3", "Climate Change Report",
      "Latest findings on global climate change impacts.", "science"),
    Document.new("doc4", "Healthy Cooking",
      "Nutritious recipes for a healthy lifestyle.", "lifestyle"),
    Document.new("doc5", "Space Exploration",
      "New discoveries in space exploration missions.", "science"),
  ]

  # Create embeddings
  embeddings = model.embed_texts(documents.map(&.content))

  # Add to store
  store.add_rows(documents.zip(embeddings.map { |e| ::Crig::OneOrMany(::Crig::Embedding).one(e) }))
  puts "   ✅ Added #{documents.size} documents"

  puts "\n5. Creating vector index..."
  index = store.index(model)
  puts "   ✅ Index created"

  puts "\n6. Performing vector search..."
  query = "scientific discoveries and research"
  puts "   Query: '#{query}'"

  puts "\n   Top 3 similar documents:"
  request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
    .query(query)
    .samples(3_u64)
    .build

  results = index.top_n(request, Document)

  results.each_with_index do |(score, doc_id, doc), i|
    puts "   #{i + 1}. #{doc.title} (score: #{score.round(4)})"
    puts "      Category: #{doc.category}"
    puts "      Content: #{doc.content[0..50]}..."
  end

  puts "\n7. Searching with filter..."
  puts "   Query: '#{query}' (filter: category = 'science')"

  filter = CrigSqlite::SqliteSearchFilter.eq("category", JSON::Any.new("science"))

  filtered_request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
    .query(query)
    .samples(3_u64)
    .filter(filter)
    .build

  filtered_results = index.top_n(filtered_request, Document)

  if filtered_results.empty?
    puts "   No results matching filter"
  else
    filtered_results.each_with_index do |(score, doc_id, doc), i|
      puts "   #{i + 1}. #{doc.title} (score: #{score.round(4)})"
    end
  end

  puts "\n8. Testing direct SQLite Vec functionality..."
  # Test that we can use vec0 virtual tables directly
  db.exec("CREATE VIRTUAL TABLE IF NOT EXISTS test_vectors USING vec0(embedding float[#{model.ndims}])")

  # Create a test embedding
  test_embedding = model.embed_texts(["test embedding"]).first
  vec_bytes = CrigSqlite.serialize_embedding(test_embedding)

  # Use INSERT OR REPLACE to handle multiple runs
  db.exec("INSERT OR REPLACE INTO test_vectors(rowid, embedding) VALUES (99, ?)", vec_bytes)
  puts "   ✅ Direct vec0 table operations work"

  db.close

  puts "\n" + "="*50
  puts "✅ Example completed successfully!"
  puts "Crig-SQLite is working with full vector search capabilities."
  puts "="*50

rescue ex : CrigSqlite::SqliteError::DatabaseError
  puts "\n❌ Database error: #{ex.message}"
  puts "This usually means the SQLite Vec extension is not loaded."
  puts "Make sure vec0.dylib is in the lib/ directory."
  exit 1
rescue ex
  puts "\n❌ Unexpected error: #{ex.message}"
  puts ex.backtrace.join("\n") if ENV["DEBUG"]?
  exit 1
end