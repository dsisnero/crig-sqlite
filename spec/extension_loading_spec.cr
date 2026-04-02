require "spec"
require "sqlite3"

describe "SQLite Extension Loading" do
  it "should have enable_load_extension method" do
    db = DB.open("sqlite3::memory:")
    db.using_connection do |conn|
      sqlite_conn = conn.as(SQLite3::Connection)
      # This should not raise undefined method error
      sqlite_conn.responds_to?(:enable_load_extension).should be_true
    end
    db.close
  end

  it "should have load_extension method" do
    db = DB.open("sqlite3::memory:")
    db.using_connection do |conn|
      sqlite_conn = conn.as(SQLite3::Connection)
      # This should not raise undefined method error
      sqlite_conn.responds_to?(:load_extension).should be_true
    end
    db.close
  end

  it "should enable extension loading" do
    db = DB.open("sqlite3::memory:")
    db.using_connection do |conn|
      sqlite_conn = conn.as(SQLite3::Connection)
      # Should not raise exception
      sqlite_conn.enable_load_extension(true)
    end
    db.close
  end

  it "should disable extension loading" do
    db = DB.open("sqlite3::memory:")
    db.using_connection do |conn|
      sqlite_conn = conn.as(SQLite3::Connection)
      sqlite_conn.enable_load_extension(true)
      # Should not raise exception
      sqlite_conn.enable_load_extension(false)
    end
    db.close
  end

  it "should load sqlite-vec extension" do
    db = DB.open("sqlite3::memory:")
    
    # Find the extension
    extension_path = nil
    ["vec0.dylib", "vec0.so"].each do |name|
      path = File.join(Dir.current, "lib", name)
      if File.exists?(path)
        extension_path = path
        break
      end
    end
    
    if extension_path.nil?
      pending "sqlite-vec extension not found - run 'make install-extension'"
    else
      db.using_connection do |conn|
        sqlite_conn = conn.as(SQLite3::Connection)
        sqlite_conn.enable_load_extension(true)
        # Should load without error
        sqlite_conn.load_extension(extension_path)
      end
      
      # Verify extension works
      db.exec("CREATE VIRTUAL TABLE test_vec USING vec0(embedding float[3])")
      db.exec("INSERT INTO test_vec(rowid, embedding) VALUES (1, '[1.0, 2.0, 3.0]')")
      
      count = db.scalar("SELECT COUNT(*) FROM test_vec").as(Int64)
      count.should eq(1)
    end
    
    db.close
  end
end