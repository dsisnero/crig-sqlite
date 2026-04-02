# crig-sqlite: SQLite vector store for Crystal
#
# This module provides SQLite-based vector storage with automatic sqlite-vec
# extension management. It implements the VectorStoreIndex trait from the
# Rig framework, enabling vector similarity search using SQLite.
#
# ## Quick Start - In-Memory Database
#
# ```
# require "crig-sqlite"
#
# # Open in-memory database (auto-downloads extension if needed)
# db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
#
# if loaded
#   store = CrigSqlite::SqliteVectorStore(Model, Doc).new(db, model)
#   store.create_table(dims)
#   store.add_rows(documents)
#   index = store.index(model)
#   results = index.top_n(request, Doc)
# end
#
# db.close
# ```
#
# ## Quick Start - File Database (Persistent)
#
# ```
# require "crig-sqlite"
#
# # Open file database - data persists between runs
# db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
#
# if loaded
#   store = CrigSqlite::SqliteVectorStore(Model, Doc).new(db, model)
#   store.create_table(dims) # Only creates if not exists
#   store.add_rows(documents)
#
#   # Search persists data
#   index = store.index(model)
#   results = index.top_n(request, Doc)
# end
#
# db.close
#
# # Reopen later - data is still there
# db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
# ```
#
# ## Architecture
#
# - Extensions: Automatic platform detection and sqlite-vec loading
# - Store: SQLite tables for documents + vec0 virtual table for embeddings
# - Index: KNN queries with filtering support
#
# ## Extension Loading
#
# The module automatically downloads pre-built sqlite-vec extensions from
# GitHub releases. No compilation needed on supported platforms.
#
# Supported platforms:
# - macOS (x86_64, ARM64)
# - Linux (x86_64, ARM64)
# - Windows (x86_64)
#
# See docs/architecture.md for detailed design.

require "sqlite3"
require "json"
require "http/client"

module CrigSqlite
  VERSION = "0.1.0"

  # Define the main error type for SQLite operations
  class SqliteError < Exception
    # Database connection or query error
    class DatabaseError < SqliteError
      def initialize(message : String, cause : Exception? = nil)
        super(message)
        @cause = cause
      end
    end

    # Serialization/deserialization error
    class SerializationError < SqliteError
      def initialize(message : String, cause : Exception? = nil)
        super(message)
        @cause = cause
      end
    end

    # Invalid column type or value
    class InvalidColumnType < SqliteError
      def initialize(message : String)
        super(message)
      end
    end
  end

  # Column definition for SQLite vector store tables
  struct Column
    getter name : String
    getter col_type : String
    getter? indexed : Bool

    def initialize(@name : String, @col_type : String, indexed : Bool = false)
      @indexed = indexed
    end

    # Mark this column as indexed
    def indexed : self
      Column.new(@name, @col_type, true)
    end
  end

  # Column value trait for SQL serialization
  module ColumnValue
    abstract def to_sql_string : String
    abstract def column_type : String
  end

  # SQLite vector store table trait
  module SqliteVectorStoreTable
    # Get table name (class method)
    def self.name : String
      raise "Not implemented"
    end

    # Get table schema (class method)
    def self.schema : Array(Column)
      raise "Not implemented"
    end

    # Create instance from database row (class method)
    def self.from_db_row(row : DB::ResultSet) : self
      raise "Not implemented"
    end

    # Instance methods
    abstract def id : String
    abstract def column_values : Array(Tuple(String, ColumnValue))
  end

  # Filter for SQLite vector search queries
  class SqliteSearchFilter
    @condition : String
    @params : Array(JSON::Any)

    def initialize(@condition : String = "", @params : Array(JSON::Any) = [] of JSON::Any)
    end

    # Equality filter
    def self.eq(key : String, value : JSON::Any) : self
      new("#{key} = ?", [value])
    end

    # Greater than filter
    def self.gt(key : String, value : JSON::Any) : self
      new("#{key} > ?", [value])
    end

    # Less than filter
    def self.lt(key : String, value : JSON::Any) : self
      new("#{key} < ?", [value])
    end

    # AND combination
    def and(other : self) : self
      SqliteSearchFilter.new(
        "(#{@condition}) AND (#{other.@condition})",
        @params + other.@params
      )
    end

    # OR combination
    def or(other : self) : self
      SqliteSearchFilter.new(
        "(#{@condition}) OR (#{other.@condition})",
        @params + other.@params
      )
    end

    # NOT operator
    def not : self
      SqliteSearchFilter.new("NOT (#{@condition})", @params)
    end

    # Null check
    def self.is_null(key : String) : self
      new("#{key} IS NULL")
    end

    # Not null check
    def self.is_not_null(key : String) : self
      new("#{key} IS NOT NULL")
    end

    # GLOB pattern matching
    def self.glob(key : String, pattern : String) : self
      new("#{key} GLOB ?", [JSON::Any.new(pattern)])
    end

    # LIKE pattern matching
    def self.like(key : String, pattern : String) : self
      new("#{key} LIKE ?", [JSON::Any.new(pattern)])
    end

    # Get SQL WHERE clause
    def to_sql : String?
      return nil if @condition.empty?
      "WHERE #{@condition}"
    end

    # Get parameters for prepared statement
    def params : Array(JSON::Any)
      @params
    end

    # Convert JSON parameters to SQLite values
    def compile_params : Array(Bool | Float64 | Int64 | String | Nil)
      @params.map do |param|
        # Handle JSON::Any by extracting the raw value
        raw = param.is_a?(JSON::Any) ? param.raw : param

        case raw
        when Nil
          nil
        when Bool
          raw.as(Bool)
        when Int64
          raw.as(Int64)
        when Int32
          raw.as(Int32).to_i64
        when Float64
          raw.as(Float64)
        when Float32
          raw.as(Float32).to_f64
        when String
          raw.as(String)
        else
          # For arrays and objects, serialize to JSON string
          param.to_json
        end
      end
    end
  end

  # SQLite vector store implementation
  #
  # Stores documents with their vector embeddings in SQLite using the
  # sqlite-vec extension. Supports both in-memory and file-based databases.
  #
  # ## Usage with In-Memory Database
  #
  # ```
  # db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
  # if loaded
  #   model = MyEmbeddingModel.new
  #   store = CrigSqlite::SqliteVectorStore(MyModel, Document).new(db, model)
  #   store.create_table(model.ndims)
  #   store.add_rows(documents)
  # end
  # ```
  #
  # ## Usage with File Database (Persistent)
  #
  # ```
  # # Create/open persistent database
  # db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
  # if loaded
  #   model = MyEmbeddingModel.new
  #   store = CrigSqlite::SqliteVectorStore(MyModel, Document).new(db, model)
  #   store.create_table(model.ndims) # Safe to call multiple times
  #   store.add_rows(documents)       # Data persists after db.close
  # end
  # db.close
  #
  # # Reopen later - data is still there
  # db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
  # store = CrigSqlite::SqliteVectorStore(MyModel, Document).new(db, model)
  # index = store.index(model)
  # results = index.top_n(request, Document)
  # ```
  class SqliteVectorStore(E, T)
    @db : DB::Database
    @embedding_model : E
    @table_name : String

    def initialize(@db : DB::Database, @embedding_model : E, @table_name : String = T.name)
      # Extension should be loaded via open_with_vec or setup_connection
      # We just check if it's loaded
    end

    # Check if SQLite Vec extension is loaded
    def sqlite_vec_loaded? : Bool
      CrigSqlite::Extensions.sqlite_vec_loaded?(@db)
    end

    # Create the vector store table with required schema
    def create_table(dims : Int32)
      # Check if extension is loaded first
      unless sqlite_vec_loaded?
        raise SqliteError::DatabaseError.new(
          "SQLite Vec extension is not loaded. " +
          "Load it using CrigSqlite::Extensions.open_with_vec or " +
          "install from: https://github.com/asg017/sqlite-vec"
        )
      end

      schema = T.schema

      # Build CREATE TABLE statement
      create_table_sql = String.build do |str|
        str << "CREATE TABLE IF NOT EXISTS #{@table_name} ("
        first = true
        schema.each do |column|
          str << ", " unless first
          str << "\n    #{column.name} #{column.col_type}"
          first = false
        end
        str << "\n)"
      end

      # Build CREATE INDEX statements
      create_indexes = [] of String
      create_indexes << "CREATE INDEX IF NOT EXISTS idx_#{@table_name}_id ON #{@table_name}(id)"

      schema.each do |column|
        if column.indexed?
          create_indexes << "CREATE INDEX IF NOT EXISTS idx_#{@table_name}_#{column.name} ON #{@table_name}(#{column.name})"
        end
      end

      # Execute in transaction
      @db.transaction do
        # Create document table
        @db.exec(create_table_sql)

        # Create indexes
        create_indexes.each do |index_sql|
          @db.exec(index_sql)
        end

        # Create embeddings table (requires SQLite Vec extension)
        @db.exec("CREATE VIRTUAL TABLE IF NOT EXISTS #{@table_name}_embeddings USING vec0(embedding float[#{dims}])")
      end
    end

    # Add documents with embeddings to the store within a transaction
    def add_rows_with_txn(documents : Array({T, ::Crig::OneOrMany(::Crig::Embedding)})) : Int64
      puts "Adding #{documents.size} documents to store" # TODO: Replace with proper logging

      last_id = 0_i64
      table_name = @table_name

      documents.each do |doc, embeddings|
        puts "Storing document with id #{doc.id}" # TODO: Replace with proper logging

        values = doc.column_values
        columns = values.map { |col_name, _| col_name }

        # Build placeholders for prepared statement
        placeholders = (1..values.size).map { |i| "?#{i}" }.join(", ")

        insert_sql = "INSERT OR REPLACE INTO #{table_name} (#{columns.join(", ")}) VALUES (#{placeholders})"

        # Execute insert with parameter values
        @db.exec(insert_sql, args: values.map { |_, val| val.to_sql_string })

        last_id = @db.scalar("SELECT last_insert_rowid()").as(Int64)

        # Insert embeddings
        embeddings_sql = "INSERT INTO #{table_name}_embeddings (rowid, embedding) VALUES (?, ?)"

        embeddings.each do |embedding|
          # Convert embedding vector to blob for SQLite
          # Note: This requires the sqlite-vec extension to understand the blob format
          vec_bytes = CrigSqlite.serialize_embedding(embedding)
          @db.exec(embeddings_sql, args: [last_id, vec_bytes])
        end
      end

      last_id
    end

    # Add documents with embeddings to the store
    def add_rows(documents : Array({T, ::Crig::OneOrMany(::Crig::Embedding)})) : Int64
      result = @db.transaction do
        add_rows_with_txn(documents)
      end

      # Ensure we return Int64 (transaction might return nil on failure)
      result || 0_i64
    end

    # Create a vector index from this store
    def index(model : E) : SqliteVectorIndex(E, T)
      SqliteVectorIndex(E, T).new(model, self)
    end
  end

  # Helper function to serialize embedding for SQLite storage
  def self.serialize_embedding(embedding : ::Crig::Embedding) : Bytes
    # Convert embedding vector to Float32 bytes for SQLite Vec extension
    # SQLite Vec expects a blob of Float32 values in little-endian format
    vec_float32 = embedding.vec.map(&.to_f32)

    # Create a byte slice
    byte_slice = Bytes.new(vec_float32.size * sizeof(Float32))

    # Copy Float32 values to byte slice
    vec_float32.each_with_index do |value, i|
      byte_offset = i * sizeof(Float32)
      IO::ByteFormat::LittleEndian.encode(value, byte_slice + byte_offset)
    end

    byte_slice
  end

  # Helper function to build WHERE clause for vector search
  def self.build_where_clause(
    request : ::Crig::VectorStore::VectorSearchRequest(SqliteSearchFilter),
    query_vec : Bytes,
  ) : Tuple(String, Array(Bool | Float64 | Int64 | String | Nil))
    # Start with distance threshold if provided
    threshold = request.threshold || 0.0
    filter = SqliteSearchFilter.gt("distance", JSON::Any.new(threshold))

    # Combine with request filter if provided
    if request_filter = request.filter
      filter = filter.and(request_filter)
    end

    # Build WHERE clause with MATCH syntax for sqlite-vec
    filter_sql = filter.to_sql
    where_clause = if filter_sql
                     condition = filter_sql.sub("WHERE ", "")
                     "WHERE e.embedding MATCH ? AND k = ? AND #{condition}"
                   else
                     "WHERE e.embedding MATCH ? AND k = ?"
                   end

    # Prepare filter parameters
    params = filter.compile_params

    {where_clause, params}
  end

  # SQLite vector index implementation
  class SqliteVectorIndex(E, T)
    @store : SqliteVectorStore(E, T)
    @embedding_model : E

    def initialize(@embedding_model : E, @store : SqliteVectorStore(E, T))
    end

    # Get the embedding model
    def embedding_model : E
      @embedding_model
    end

    # Get the vector store
    def store : SqliteVectorStore(E, T)
      @store
    end

    # Find top N similar documents
    def top_n(request : ::Crig::VectorStore::VectorSearchRequest(SqliteSearchFilter), type : D.class) : Array({Float64, String, D}) forall D
      # Embed the query text
      prompt_embedding = @embedding_model.embed_text(request.query)
      query_vec = CrigSqlite.serialize_embedding(prompt_embedding)

      table_name = T.name
      db = @store.@db

      where_clause, filter_params = CrigSqlite.build_where_clause(request, query_vec)

      # Build the similarity search query with document data
      # We need to select all columns from the document table
      sql = String.build do |str|
        str << "SELECT d.*, (1 - vec_distance_cosine(?, e.embedding)) as distance"
        str << "\nFROM #{table_name}_embeddings e"
        str << "\nJOIN #{table_name} d ON e.rowid = d.rowid"
        str << "\n#{where_clause}" unless where_clause.empty?
        str << "\nORDER BY distance DESC"
        str << "\nLIMIT ?"
      end

      # Build parameters: query vector for distance + query vector for MATCH + k + filter params + samples limit
      params = [query_vec.as(DB::Any), query_vec.as(DB::Any), request.samples.to_i64.as(DB::Any)] + filter_params + [request.samples.to_i64.as(DB::Any)]

      results = [] of {Float64, String, D}

      db.query(sql, args: params) do |result_set|
        result_set.each do
          # Read document columns first (all columns from d.*)
          doc = D.from_db_row(result_set)
          # Then read the distance column
          distance = result_set.read.as(Float64)
          results << {distance, doc.id, doc}
        end
      end

      results
    end
  end
end

# Implement ColumnValue for standard types (outside module to avoid conflicts)
class String
  include CrigSqlite::ColumnValue

  def to_sql_string : String
    self
  end

  def column_type : String
    "TEXT"
  end
end

struct Int32
  include CrigSqlite::ColumnValue

  def to_sql_string : String
    self.to_s
  end

  def column_type : String
    "INTEGER"
  end
end

struct Float64
  include CrigSqlite::ColumnValue

  def to_sql_string : String
    self.to_s
  end

  def column_type : String
    "REAL"
  end
end

# Extension loading utilities for SQLite Vec
#
# This module handles automatic detection and loading of the sqlite-vec
# extension. It searches standard paths, downloads pre-built extensions
# if needed, and loads them using SQLite's extension loading API.
#
# ## Usage
#
# ```
# # Simplest approach - handles everything automatically
# db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
#
# # Or find extension manually
# path = CrigSqlite::Extensions.find_sqlite_vec_extension
# ```
#
# ## Extension Search Order
#
# 1. SQLITE_VEC_PATH environment variable
# 2. Next to executable (for packaged apps)
# 3. Project lib/ directory
# 4. System library paths (/usr/local/lib, etc.)
# 5. Homebrew paths (macOS)
# 6. User home directory (~/.local/lib)
#
# ## Platform Detection
#
# Extensions are named vec0-{platform}-{arch}.{ext}:
# - vec0-darwin-arm64.dylib (macOS Apple Silicon)
# - vec0-darwin-x86_64.dylib (macOS Intel)
# - vec0-linux-x86_64.so (Linux x86_64)
# - vec0-windows-x86_64.dll (Windows)
module CrigSqlite::Extensions
  # Find the SQLite Vec extension file
  # Searches standard paths and returns the first matching extension.
  # Returns nil if no extension is found.
  def self.find_sqlite_vec_extension : String?
    # Determine extension name based on platform
    ext_name = platform_extension_name

    # Search paths in order of priority
    search_paths = [] of String

    # 1. Environment variable
    if env_path = ENV["SQLITE_VEC_PATH"]?
      search_paths << env_path
    end

    # 2. Next to executable (for packaged applications)
    if exe_dir = Process.executable_path
      search_paths << File.dirname(exe_dir)
      search_paths << File.join(File.dirname(exe_dir), "lib")
    end

    # 3. Project lib directory (for development)
    search_paths << File.join(Dir.current, "lib")

    # 4. System library paths
    search_paths << "/usr/local/lib"
    search_paths << "/usr/lib"
    {% if flag?(:darwin) %}
      search_paths << "/opt/homebrew/lib"
      search_paths << "/usr/local/opt/sqlite/lib"
    {% end %}

    # 5. User home directory
    if home = ENV["HOME"]?
      search_paths << File.join(home, ".local", "lib")
    end

    # Try each path
    search_paths.each do |path|
      full_path = File.join(path, ext_name)
      if File.exists?(full_path)
        return full_path
      end

      # Also try without platform-specific name (for backwards compatibility)
      alt_name =
        {% if flag?(:darwin) %}
          "vec0.dylib"
        {% elsif flag?(:linux) %}
          "vec0.so"
        {% elsif flag?(:windows) %}
          "vec0.dll"
        {% else %}
          "vec0"
        {% end %}

      alt_path = File.join(path, alt_name)
      if File.exists?(alt_path)
        return alt_path
      end
    end

    nil
  end

  # Get platform-specific extension name
  private def self.platform_extension_name : String
    # Format: vec0-<platform>-<arch>.<ext>
    platform =
      {% if flag?(:darwin) %}
        "darwin"
      {% elsif flag?(:linux) %}
        "linux"
      {% elsif flag?(:windows) %}
        "windows"
      {% else %}
        "unknown"
      {% end %}

    arch =
      {% if flag?(:x86_64) %}
        "x86_64"
      {% elsif flag?(:aarch64) || flag?(:arm64) %}
        "aarch64"
      {% elsif flag?(:i686) || flag?(:i386) %}
        "i686"
      {% else %}
        "unknown"
      {% end %}

    ext =
      {% if flag?(:darwin) %}
        "dylib"
      {% elsif flag?(:linux) %}
        "so"
      {% elsif flag?(:windows) %}
        "dll"
      {% else %}
        ""
      {% end %}

    "vec0-#{platform}-#{arch}.#{ext}"
  end

  # Check if SQLite Vec extension is loaded by trying to execute a vec function
  def self.sqlite_vec_loaded?(db : DB::Database) : Bool
    # Try to create a vec0 virtual table - this is the main functionality
    db.exec("CREATE VIRTUAL TABLE IF NOT EXISTS __test_vec USING vec0(embedding float[3])")
    db.exec("DROP TABLE IF EXISTS __test_vec")
    true
  rescue
    false
  end

  # Initialize a database connection with SQLite Vec extension loaded
  #
  # This is the main entry point for using crig-sqlite. It handles:
  # 1. Opening database with proper connection pooling
  # 2. Finding or downloading the sqlite-vec extension
  # 3. Loading the extension on all connections
  # 4. Verifying the extension works
  #
  # ## Parameters
  #
  # - path: Database path. Use ":memory:" for in-memory database.
  #         For file databases, use regular file path.
  #
  # ## Returns
  #
  # Tuple of (database, extension_loaded):
  # - database: DB::Database instance ready for use
  # - extension_loaded: true if sqlite-vec is available
  #
  # ## Examples
  #
  # ### In-Memory Database (Fast, No Persistence)
  #
  # ```
  # # Data is lost when connection closes
  # db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
  #
  # if loaded
  #   store = CrigSqlite::SqliteVectorStore(Model, Doc).new(db, model)
  #   store.create_table(dims)
  #   store.add_rows(documents)
  #   results = store.index(model).top_n(request, Doc)
  # end
  #
  # db.close
  # ```
  #
  # ### File Database (Persistent Storage)
  #
  # ```
  # # First run - create and populate database
  # db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
  # if loaded
  #   store = CrigSqlite::SqliteVectorStore(Model, Doc).new(db, model)
  #   store.create_table(dims)
  #   store.add_rows(documents)
  # end
  # db.close
  #
  # # Later runs - reopen existing database
  # db, loaded = CrigSqlite::Extensions.open_with_vec("my_vectors.db")
  # if loaded
  #   store = CrigSqlite::SqliteVectorStore(Model, Doc).new(db, model)
  #   # Data is still here from previous run!
  #   results = store.index(model).top_n(request, Doc)
  # end
  # db.close
  # ```
  #
  # ### Custom Extension Path
  #
  # ```
  # # If extension is in non-standard location
  # ENV["SQLITE_VEC_PATH"] = "/path/to/vec0.dylib"
  # db, loaded = CrigSqlite::Extensions.open_with_vec("data.db")
  # ```
  #
  # ## Connection Pooling
  #
  # For in-memory databases, uses named in-memory databases
  # (`file:crig_sqlite_mem?mode=memory&cache=shared`) instead of `:memory:`
  # to allow connections in the pool to share the same database.
  #
  # File databases work normally - all connections access the same file.
  def self.open_with_vec(path : String = ":memory:") : Tuple(DB::Database, Bool)
    # If using in-memory database, use named in-memory to allow connection sharing
    uri = if path == ":memory:"
            # Use named in-memory database for connection pooling
            "sqlite3:file:crig_sqlite_mem?mode=memory&cache=shared"
          else
            "sqlite3:#{path}"
          end

    db = DB.open(uri)

    # Try to find and load the extension using setup_connection
    loaded = false
    extension_path = find_sqlite_vec_extension

    # If extension not found, try to download it
    unless extension_path
      extension_path = try_download_extension
    end

    if extension_path
      # Use setup_connection to load extension on each connection
      db.setup_connection do |conn|
        sqlite_conn = conn.as(SQLite3::Connection)
        # Enable extension loading
        sqlite_conn.enable_load_extension(true)
        # Load the extension
        sqlite_conn.load_extension(extension_path)
      end

      # Test if extension is loaded
      loaded = sqlite_vec_loaded?(db)
    end

    {db, loaded}
  end

  # Try to download the sqlite-vec extension
  private def self.try_download_extension : String?
    puts "SQLite Vec extension not found. Attempting to download..."

    # Determine platform for download
    platform =
      {% if flag?(:darwin) %}
        {% if flag?(:aarch64) || flag?(:arm64) %}
          "macos-aarch64"
        {% else %}
          "macos-x86_64"
        {% end %}
      {% elsif flag?(:linux) %}
        {% if flag?(:aarch64) || flag?(:arm64) %}
          "linux-aarch64"
        {% else %}
          "linux-x86_64"
        {% end %}
      {% elsif flag?(:windows) %}
        "windows-x86_64"
      {% else %}
        return nil
      {% end %}

    version = "0.1.9"
    url = "https://github.com/asg017/sqlite-vec/releases/download/v#{version}/sqlite-vec-#{version}-loadable-#{platform}.tar.gz"

    # Create lib directory
    lib_dir = File.join(Dir.current, "lib")
    Dir.mkdir_p(lib_dir)

    # Download and extract
    temp_file = File.tempname("sqlite-vec")

    begin
      # Download
      puts "Downloading sqlite-vec extension for #{platform}..."
      HTTP::Client.get(url) do |response|
        File.write(temp_file, response.body_io)
      end

      # Extract
      puts "Extracting..."
      Process.run("tar", ["-xzf", temp_file, "-C", lib_dir])

      # Find the extracted file
      ext_name = platform_extension_name
      extracted_files = Dir.glob(File.join(lib_dir, "vec0*"))

      if extracted_files.empty?
        puts "Failed to extract extension"
        return nil
      end

      # Use the first extracted file
      extension_path = extracted_files.first

      # Rename to platform-specific name for future use
      target_path = File.join(lib_dir, ext_name)
      unless extension_path == target_path
        File.rename(extension_path, target_path)
        extension_path = target_path
      end

      puts "✅ Extension downloaded to #{extension_path}"
      return extension_path
    rescue ex
      puts "Failed to download extension: #{ex.message}"
      puts "You can manually download from: #{url}"
      puts "Or compile from source: ./scripts/compile_sqlite_vec.sh"
      return nil
    ensure
      File.delete(temp_file) if File.exists?(temp_file)
    end
  end
end
