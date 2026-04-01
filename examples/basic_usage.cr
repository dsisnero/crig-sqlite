#!/usr/bin/env crystal
# Basic example of using crig-sqlite for vector search

require "../src/crig-sqlite"

# Define a simple document type
class Article
  include JSON::Serializable
  include CrigSqlite::SqliteVectorStoreTable

  getter id : String
  getter title : String
  getter content : String

  def initialize(@id : String, @title : String, @content : String)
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
    ]
  end

  # SqliteVectorStoreTable class methods
  def self.name : String
    "articles"
  end

  def self.schema : Array(CrigSqlite::Column)
    [
      CrigSqlite::Column.new("id", "TEXT PRIMARY KEY"),
      CrigSqlite::Column.new("title", "TEXT"),
      CrigSqlite::Column.new("content", "TEXT"),
    ]
  end

  def self.from_db_row(row : DB::ResultSet) : self
    id = row.read(String)
    title = row.read(String)
    content = row.read(String)
    new(id, title, content)
  end
end

# Mock embedding model for demonstration
class SimpleEmbeddingModel
  include ::Crig::Embeddings::EmbeddingModel

  def max_documents : Int32
    100
  end

  def ndims : Int32
    3  # Small dimension for testing
  end

  def embed_texts(texts : Enumerable(String)) : Array(::Crig::Embedding)
    # Simple mock embedding: convert text to a simple vector
    texts.map_with_index do |text, i|
      # Create a simple deterministic embedding based on text length
      vec = Array.new(ndims) do |j|
        (text.size.to_f + i.to_f + j.to_f) / 10.0
      end
      ::Crig::Embedding.new(text, vec)
    end.to_a
  end
end

puts "=== Crig-SQLite Vector Store Example ==="
puts

# Check if sqlite-vec extension is available
puts "1. Checking for SQLite Vec extension..."
db, extension_loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
if extension_loaded
  puts "   ✅ SQLite Vec extension loaded successfully"
else
  puts "   ⚠️  SQLite Vec extension not loaded. Vector search will not work."
  puts "   Run: ./scripts/download_sqlite_vec.sh"
  exit 1
end

puts
puts "2. Creating vector store and embedding model..."
model = SimpleEmbeddingModel.new
store = CrigSqlite::SqliteVectorStore(SimpleEmbeddingModel, Article).new(db, model)

puts "3. Creating table with #{model.ndims} dimensions..."
store.create_table(model.ndims)
puts "   ✅ Table created"

puts
puts "4. Adding sample articles..."
articles = [
  Article.new("article1", "Introduction to AI",
    "Artificial Intelligence is transforming the world."),
  Article.new("article2", "Machine Learning Basics",
    "Machine learning algorithms learn from data."),
  Article.new("article3", "Deep Learning Explained",
    "Deep learning uses neural networks with many layers."),
  Article.new("article4", "Natural Language Processing",
    "NLP helps computers understand human language."),
  Article.new("article5", "Computer Vision Applications",
    "Computer vision enables machines to see and interpret images."),
]

# Create embeddings for each article
embeddings = model.embed_texts(articles.map(&.content))

# Add articles to the store
store.add_rows(articles.zip(embeddings.map { |e| ::Crig::OneOrMany(::Crig::Embedding).one(e) }))
puts "   ✅ Added #{articles.size} articles"

puts
puts "5. Creating vector index..."
index = store.index(model)
puts "   ✅ Index created"

puts
puts "6. Performing vector search..."
puts "   Searching for articles similar to: 'AI and machine learning'"

# Create a search request
request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
  .query("AI and machine learning")
  .samples(3_u64)  # Get top 3 results
  .build

# Perform the search
results = index.top_n(request, Article)

puts
puts "7. Search Results:"
results.each_with_index do |(score, id, article), i|
  puts "   #{i + 1}. Score: #{score.round(4)}, ID: #{id}"
  puts "      Title: #{article.title}"
  puts "      Content: #{article.content[0..50]}..."
end

puts
puts "8. Searching with filter..."
# Create a filter to only get articles with "Learning" in the title
filter = CrigSqlite::SqliteSearchFilter.like("title", "%Learning%")
request_with_filter = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
  .query("neural networks")
  .samples(2_u64)
  .filter(filter)
  .build

filtered_results = index.top_n(request_with_filter, Article)

puts "   Filtered results (title contains 'Learning'):"
filtered_results.each_with_index do |(score, id, article), i|
  puts "   #{i + 1}. Score: #{score.round(4)}, ID: #{id}"
  puts "      Title: #{article.title}"
end

puts
puts "9. Testing embedding serialization..."
embedding = ::Crig::Embedding.new("test", [1.0, 2.0, 3.0])
serialized = CrigSqlite.serialize_embedding(embedding)
puts "   ✅ Embedding serialized to #{serialized.size} bytes"

puts
puts "=== Example Complete ==="
db.close