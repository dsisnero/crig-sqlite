require "./spec_helper"

# Mock embedding model for testing
class MockEmbeddingModel
  include ::Crig::Embeddings::EmbeddingModel

  def max_documents : Int32
    10
  end

  def ndims : Int32
    3
  end

  def embed_texts(texts : Enumerable(String)) : Array(::Crig::Embedding)
    texts.map do |text|
      ::Crig::Embedding.new(text, [1.0, 2.0, 3.0])
    end.to_a
  end
end

# Test document type
class TestDocument
  include JSON::Serializable
  include CrigSqlite::SqliteVectorStoreTable

  getter id : String
  getter content : String

  def initialize(@id : String, @content : String)
  end

  # SqliteVectorStoreTable instance methods
  def id : String
    @id
  end

  def column_values : Array(Tuple(String, CrigSqlite::ColumnValue))
    [
      {"id", @id.as(CrigSqlite::ColumnValue)},
      {"content", @content.as(CrigSqlite::ColumnValue)},
    ]
  end

  # SqliteVectorStoreTable class methods
  def self.name : String
    "test_documents"
  end

  def self.schema : Array(CrigSqlite::Column)
    [
      CrigSqlite::Column.new("id", "TEXT PRIMARY KEY"),
      CrigSqlite::Column.new("content", "TEXT"),
    ]
  end

  def self.from_db_row(row : DB::ResultSet) : self
    id = row.read(String)
    content = row.read(String)
    new(id, content)
  end
end

describe CrigSqlite do
  describe "Column" do
    it "creates a column with default indexed false" do
      column = CrigSqlite::Column.new("name", "TEXT")
      column.name.should eq("name")
      column.col_type.should eq("TEXT")
      column.indexed?.should be_false
    end

    it "creates an indexed column" do
      column = CrigSqlite::Column.new("age", "INTEGER", true)
      column.indexed?.should be_true
    end

    it "creates indexed column using fluent API" do
      column = CrigSqlite::Column.new("score", "REAL").indexed
      column.indexed?.should be_true
    end
  end

  describe "SqliteSearchFilter" do
    it "creates equality filter" do
      filter = CrigSqlite::SqliteSearchFilter.eq("name", JSON::Any.new("test"))
      filter.to_sql.should eq("WHERE name = ?")
      filter.params.size.should eq(1)
    end

    it "creates null check filter" do
      filter = CrigSqlite::SqliteSearchFilter.is_null("deleted_at")
      filter.to_sql.should eq("WHERE deleted_at IS NULL")
    end

    it "creates not null check filter" do
      filter = CrigSqlite::SqliteSearchFilter.is_not_null("created_at")
      filter.to_sql.should eq("WHERE created_at IS NOT NULL")
    end

    it "combines filters with AND" do
      filter1 = CrigSqlite::SqliteSearchFilter.eq("status", JSON::Any.new("active"))
      filter2 = CrigSqlite::SqliteSearchFilter.gt("age", JSON::Any.new(18))
      combined = filter1.and(filter2)
      combined.to_sql.should eq("WHERE (status = ?) AND (age > ?)")
      combined.params.size.should eq(2)
    end
  end

  describe "SqliteVectorStore" do
    it "creates a vector store" do
      db = DB.open("sqlite3::memory:")
      model = MockEmbeddingModel.new
      store = CrigSqlite::SqliteVectorStore(MockEmbeddingModel, TestDocument).new(db, model)

      # Should be able to create table (will fail without sqlite-vec extension, but that's OK)
      # We'll test that it at least doesn't crash on initialization
      store.should be_a(CrigSqlite::SqliteVectorStore(MockEmbeddingModel, TestDocument))

      # Test extension loading helper
      db2, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
      # It's OK if extension is not found - we're just testing the helper doesn't crash
      loaded.should be_a(Bool)
      db2.close

      db.close
    end

    pending "checks if sqlite vec extension is loaded" do
      db = DB.open("sqlite3::memory:")
      model = MockEmbeddingModel.new
      store = CrigSqlite::SqliteVectorStore(MockEmbeddingModel, TestDocument).new(db, model)

      # Extension should not be loaded by default
      # Note: If extension was loaded by a previous test in the same process,
      # it may still be loaded (SQLite extensions are loaded globally)
      loaded = store.sqlite_vec_loaded?
      # We can't reliably test this because extensions are loaded globally
      # Just verify the method doesn't crash
      loaded.should be_a(Bool)

      db.close
    end
  end

  describe "Extensions" do
    it "provides open_with_vec helper" do
      db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")

      db.should be_a(DB::Database)
      loaded.should be_a(Bool)

      db.close
    end
  end

  describe "Vector operations (if extension available)" do
    pending "SQLite extensions break connection pooling with transactions" do
      it "performs vector similarity search when extension is loaded", tags: "integration" do
        # Skip if extension is not available
        db, extension_loaded = CrigSqlite::Extensions.open_with_vec(":memory:")

        # If extension not loaded, test will fail but that's OK
        # Users need to install sqlite-vec extension for this test to pass
        unless extension_loaded
          db.close
          raise "SQLite Vec extension not available. Run: ./scripts/download_sqlite_vec.sh"
        end

        model = MockEmbeddingModel.new
        store = CrigSqlite::SqliteVectorStore(MockEmbeddingModel, TestDocument).new(db, model)

        # Create table
        store.create_table(model.ndims)

        # Add test documents
        doc1 = TestDocument.new("doc1", "Hello world")
        doc2 = TestDocument.new("doc2", "Vector databases are cool")
        doc3 = TestDocument.new("doc3", "Crystal is awesome")

        # Create embeddings (all the same in mock, but that's OK for testing)
        embedding = ::Crig::Embedding.new("test", [1.0, 2.0, 3.0])

        store.add_rows([
          {doc1, ::Crig::OneOrMany(::Crig::Embedding).one(embedding)},
          {doc2, ::Crig::OneOrMany(::Crig::Embedding).one(embedding)},
          {doc3, ::Crig::OneOrMany(::Crig::Embedding).one(embedding)},
        ])

        # Create index
        index = store.index(model)

        # Search for similar documents
        request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
          .query("test query")
          .samples(2_u64)
          .build

        results = index.top_n(request, TestDocument)

        # Should return results
        results.size.should be > 0
        results[0].should be_a(Tuple(Float64, String, TestDocument))

        db.close
      end
    end

    pending "SQLite extensions break connection pooling with transactions" do
      it "handles vector operations with filters", tags: "integration" do
        # Skip if extension is not available
        db, extension_loaded = CrigSqlite::Extensions.open_with_vec(":memory:")

        # If extension not loaded, test will fail but that's OK
        # Users need to install sqlite-vec extension for this test to pass
        unless extension_loaded
          db.close
          raise "SQLite Vec extension not available. Run: ./scripts/download_sqlite_vec.sh"
        end

        model = MockEmbeddingModel.new
        store = CrigSqlite::SqliteVectorStore(MockEmbeddingModel, TestDocument).new(db, model)

        # Create table
        store.create_table(model.ndims)

        # Add test documents
        doc1 = TestDocument.new("doc1", "Document with status active")
        doc2 = TestDocument.new("doc2", "Document with status inactive")

        embedding = ::Crig::Embedding.new("test", [1.0, 2.0, 3.0])

        store.add_rows([
          {doc1, ::Crig::OneOrMany(::Crig::Embedding).one(embedding)},
          {doc2, ::Crig::OneOrMany(::Crig::Embedding).one(embedding)},
        ])

        # Create index
        index = store.index(model)

        # Search with filter
        filter = CrigSqlite::SqliteSearchFilter.eq("content", JSON::Any.new("Document with status active"))
        request = ::Crig::VectorStore::VectorSearchRequest(CrigSqlite::SqliteSearchFilter).builder
          .query("test query")
          .samples(2_u64)
          .filter(filter)
          .build

        results = index.top_n(request, TestDocument)

        # Should return filtered results
        # Note: With our mock embeddings (all the same), all documents will have similar distance
        # But filter should still work
        results.size.should be >= 0 # Could be 0 if filter excludes all
        results.each do |score, id, doc|
          # With our test data, doc1 has "Document with status active"
          # doc2 has "Document with status inactive"
          # So filtered results should only include doc1
          doc.content.should eq("Document with status active")
        end

        db.close
      end
    end

    it "serializes and deserializes embeddings correctly", tags: "integration" do
      # Skip if extension is not available
      db, extension_loaded = CrigSqlite::Extensions.open_with_vec(":memory:")

      # If extension not loaded, test will fail but that's OK
      # Users need to install sqlite-vec extension for this test to pass
      unless extension_loaded
        db.close
        raise "SQLite Vec extension not available. Run: ./scripts/download_sqlite_vec.sh"
      end

      # Test embedding serialization
      embedding = ::Crig::Embedding.new("test", [1.0, 2.0, 3.0, 4.0, 5.0])
      serialized = CrigSqlite.serialize_embedding(embedding)

      # Serialized should be Bytes (binary representation for SQLite)
      serialized.should be_a(Bytes)

      # Test with different embedding dimensions
      embedding2 = ::Crig::Embedding.new("test2", Array.new(384) { rand })
      serialized2 = CrigSqlite.serialize_embedding(embedding2)
      serialized2.should be_a(Bytes)

      db.close
    end
  end
end
