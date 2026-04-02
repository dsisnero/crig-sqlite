# Minimal Reproduction for SQLite Extension Loading Issue

## Problem

The Crystal SQLite3 shard (`crystal-lang/crystal-sqlite3`) does not expose SQLite's extension loading API (`sqlite3_enable_load_extension` and `sqlite3_load_extension`), making it impossible to load SQLite extensions at runtime.

## Reproduction Steps

### 1. With system SQLite (macOS)

```crystal
# test_extension_loading.cr
require "sqlite3"

db = DB.open("sqlite3::memory:")
db.using_connection do |conn|
  # These methods don't exist in the original shard
  conn.as(SQLite3::Connection).enable_load_extension(true)
  conn.as(SQLite3::Connection).load_extension("/path/to/extension.dylib")
end
```

Error:
```
Error: undefined method 'enable_load_extension' for SQLite3::Connection
```

### 2. After adding bindings (linker fails)

```crystal
# After adding lib bindings, compilation succeeds but linking fails
# because system SQLite on macOS has extension loading disabled

Undefined symbols for architecture arm64:
  "_sqlite3_enable_load_extension"
  "_sqlite3_load_extension"
```

### 3. With Homebrew SQLite (works)

```bash
# Install Homebrew SQLite with extension support
brew install sqlite

# Set library path to use Homebrew SQLite
export LIBRARY_PATH="$(brew --prefix sqlite)/lib:$LIBRARY_PATH"

# Now it works
crystal test_extension_loading.cr
```

## Expected Behavior

The SQLite3 shard should:
1. Expose `enable_load_extension` and `load_extension` bindings in `lib_sqlite3.cr`
2. Provide `enable_load_extension(enabled : Bool)` method on `Connection`
3. Provide `load_extension(path : String, entry_point : String? = nil)` method on `Connection`
4. Document that extension loading requires SQLite with extension support enabled

## Proposed Fix

### 1. Add bindings to `lib_sqlite3.cr`

```crystal
fun enable_load_extension = sqlite3_enable_load_extension(SQLite3, onoff : Int32) : Int32
fun load_extension = sqlite3_load_extension(SQLite3, zFile : UInt8*, zProc : UInt8*, pzErrMsg : UInt8**) : Int32
```

### 2. Add methods to `connection.cr`

```crystal
# Enable extension loading
def enable_load_extension(enabled : Bool = true) : Nil
  check LibSQLite3.enable_load_extension(@db, enabled ? 1 : 0)
end

# Load an extension
def load_extension(path : String, entry_point : String? = nil) : Nil
  check LibSQLite3.load_extension(@db, path, entry_point, nil)
end
```

## Why This Is Important

SQLite extensions provide valuable functionality:
- `sqlite-vec`: Vector similarity search for AI applications
- `sqlite-json`: Enhanced JSON support
- `sqlite-fts5`: Full-text search
- Custom extensions: Domain-specific functionality

Without extension loading, Crystal applications cannot leverage these powerful SQLite extensions.

## Environment

- Crystal: 1.19.1
- OS: macOS 14.5 (ARM64)
- SQLite3 shard: 0.22.0
- Upstream: https://github.com/crystal-lang/crystal-sqlite3