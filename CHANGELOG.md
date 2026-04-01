# CHANGELOG

All notable changes to crig-sqlite will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2025-04-01

### Added

- **Core vector store implementation**
  - `SqliteVectorStore` class for storing documents with embeddings
  - `SqliteVectorIndex` for vector similarity search
  - `SqliteSearchFilter` for building query filters

- **Automatic extension loading**
  - `Extensions.open_with_vec()` - Main entry point with auto-download
  - `Extensions.find_sqlite_vec_extension()` - Platform-aware search
  - `Extensions.sqlite_vec_loaded?()` - Health check
  - Automatic download of pre-built sqlite-vec extensions
  - Support for macOS, Linux, and Windows

- **Document model system**
  - `SqliteVectorStoreTable` trait for document types
  - `Column` struct for schema definition
  - `ColumnValue` trait for SQL serialization

- **Connection pooling support**
  - Named in-memory databases for connection sharing
  - `setup_connection` for per-connection extension loading
  - Proper handling of SQLite's extension loading API

- **Build and distribution**
  - `scripts/install_sqlite_vec.sh` - Platform-specific installer
  - `scripts/package.sh` - Release packaging
  - `.github/workflows/release.yml` - Multi-platform CI/CD
  - Makefile with `deps`, `install-extension`, `package` targets

- **Documentation**
  - Complete README with usage examples
  - Architecture documentation in docs/
  - API reference for all public methods
  - File database example (`examples/file_database_example.cr`)

### Changed

- Modified SQLite3 shard to add extension loading functions
  - Added `enable_load_extension` to `SQLite3::Connection`
  - Added `load_extension` to `SQLite3::Connection`
  - Added bindings in `lib_sqlite3.cr`

### Technical Details

- **sqlite-vec version**: 0.1.9
- **Crystal version**: >= 1.19.1
- **Dependencies**: crystal-sqlite3, crig

### Platform Support

| Platform | Status | Extension File |
|----------|--------|----------------|
| macOS x86_64 | ✅ Supported | `vec0-darwin-x86_64.dylib` |
| macOS ARM64 | ✅ Supported | `vec0-darwin-arm64.dylib` |
| Linux x86_64 | ✅ Supported | `vec0-linux-x86_64.so` |
| Linux ARM64 | ✅ Supported | `vec0-linux-arm64.so` |
| Windows x86_64 | ✅ Supported | `vec0-windows-x86_64.dll` |

### Upstream Source

- **Rust implementation**: https://github.com/0xPlaygrounds/rig.git
- **Path**: `rig-integrations/rig-sqlite/`
- **Commit**: `0b2cc0817be5b60d8c843de2ab7529f575442cd8`

## [Unreleased]

### Planned

- Add examples with real embedding models (OpenAI, Ollama)
- Performance benchmarks
- Additional filter operators
- Batch operations for better performance

---

## How to Update This CHANGELOG

1. Add new entries under `[Unreleased]`
2. When releasing, move items to a new version section
3. Follow the format: `### Added/Changed/Deprecated/Removed/Fixed/Security`
4. Include links to issues/PRs where applicable
5. Reference upstream commits when porting changes