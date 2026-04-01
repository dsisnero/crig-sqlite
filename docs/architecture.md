# Architecture

## Overview

crig-sqlite is a Crystal vector store powered by SQLite and the sqlite-vec extension. It provides vector similarity search capabilities by leveraging SQLite's virtual table system and the sqlite-vec extension.

## System Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                     Crystal Application                     │
├─────────────────────────────────────────────────────────────┤
│                      crig-sqlite (this shard)               │
│  ┌───────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │ SqliteVector   │  │  Extensions  │  │ SqliteSearch     │  │
│  │ Store          │  │  (loading)   │  │ Filter           │  │
│  └───────┬───────┘  └──────┬───────┘  └────────┬─────────┘  │
│          │                 │                    │            │
│          └─────────────────┼────────────────────┘            │
│                            │                                 │
├────────────────────────────┼─────────────────────────────────┤
│                      crig (embedding models)                 │
│                            │                                 │
├────────────────────────────┼─────────────────────────────────┤
│                   crystal-sqlite3 (DB shard)                 │
│  ┌───────────────┐  ┌──────┴───────┐  ┌──────────────────┐  │
│  │ Connection    │  │ Extension    │  │ ResultSet         │  │
│  │ Pool          │  │ Loading      │  │                   │  │
│  └───────────────┘  └──────────────┘  └──────────────────┘  │
│                            │                                 │
├────────────────────────────┼─────────────────────────────────┤
│                    SQLite + sqlite-vec                        │
│  ┌───────────────┐  ┌──────┴───────┐  ┌──────────────────┐  │
│  │ Tables        │  │ vec0 Virtual │  │ KNN Queries      │  │
│  │               │  │ Tables       │  │                  │  │
│  └───────────────┘  └──────────────┘  └──────────────────┘  │
└─────────────────────────────────────────────────────────────┘
```

## Component Architecture

### Extension Loading System

The extension loading system handles platform detection and automatic downloading of pre-built sqlite-vec extensions.

```
Extensions Module
├── open_with_vec(path)          # Main entry point
│   ├── Detect platform          # OS + architecture
│   ├── Find extension           # Search lib/ directory
│   ├── Download if missing      # From GitHub releases
│   └── Load with setup_connection  # Per-connection loading
├── find_sqlite_vec_extension    # Platform-aware search
└── sqlite_vec_loaded?           # Health check
```

Key design decisions:
- Uses `DB::Database#setup_connection` to load extension on each connection
- Downloads pre-built extensions from GitHub releases (no compilation needed)
- Searches standard paths: project lib/, system lib/, Homebrew paths

### Vector Store Architecture

```
SqliteVectorStore(E, T)
├── Document Table (metadata)
│   └── id TEXT PRIMARY KEY, columns...
├── Embeddings Table (vec0 virtual table)
│   └── rowid → embedding vector
└── Indexes
    └── Fast metadata lookups

SqliteVectorIndex(E, T)
├── top_n(request, type)    # Full document results
├── top_n_ids(request)      # ID-only results
└── Filter compilation
    └── WHERE clause generation
```

### Database Connection Handling

Challenge: SQLite in-memory databases are connection-specific.

Solution: Named in-memory databases with shared cache.

```
:memory:                          → Private per connection
file:crig_sqlite_mem?mode=memory  → Shared across connections
```

## Data Flow

### Document Insertion

```
1. User calls store.add_rows([document, embedding])
2. Serialize document metadata to SQL
3. Serialize embedding to binary blob
4. INSERT INTO documents (id, cols...)
5. INSERT INTO embeddings (rowid, embedding)
6. Transaction commits both
```

### Vector Search

```
1. User calls index.top_n(request, type)
2. Build query: SELECT ... WHERE embedding MATCH ?
3. Apply filters (distance threshold, metadata)
4. Execute KNN query via sqlite-vec
5. Deserialize results to Document objects
6. Return [(score, id, document), ...]
```

## Extension Distribution

### Pre-built Binaries

sqlite-vec provides pre-built extensions for each platform:

| Platform | File | GitHub Asset |
|----------|------|--------------|
| macOS x86_64 | `vec0.dylib` | `sqlite-vec-0.1.9-loadable-macos-x86_64.tar.gz` |
| macOS ARM64 | `vec0.dylib` | `sqlite-vec-0.1.9-loadable-macos-aarch64.tar.gz` |
| Linux x86_64 | `vec0.so` | `sqlite-vec-0.1.9-loadable-linux-x86_64.tar.gz` |
| Linux ARM64 | `vec0.so` | `sqlite-vec-0.1.9-loadable-linux-aarch64.tar.gz` |
| Windows x86_64 | `vec0.dll` | `sqlite-vec-0.1.9-loadable-windows-x86_64.tar.gz` |

### Installation Flow

```
make install-extension
    ↓
scripts/install_sqlite_vec.sh
    ↓
Detect platform (uname -s, uname -m)
    ↓
Download tar.gz from GitHub
    ↓
Extract to lib/
    ↓
Rename to vec0.{dylib,so,dll}
```

## Upstream Source of Truth

**Upstream**: https://github.com/0xPlaygrounds/rig.git
**Path**: `rig-integrations/rig-sqlite/`
**Commit**: `0b2cc0817be5b60d8c843de2ab7529f575442cd8`
**Rust crate**: `sqlite-vec` v0.1.x (not v0.9.x)

### Key Differences from Rust Implementation

| Rust | Crystal | Reason |
|------|---------|--------|
| `sqlite3_auto_extension` | `sqlite3_load_extension` | Rust static links; Crystal loads dynamically |
| Compile-time linking | Runtime download | Easier installation for Crystal users |
| Single connection | Connection pool support | Crystal DB supports pooling |
| `:memory:` | Named in-memory db | Sharing across connections |

## Quality Gates

All changes must pass:
- `make format` - Crystal formatting
- `make lint` - Code linting with ameba
- `make test` - Test suite (13 examples, 0 failures)

## References

- [sqlite-vec](https://github.com/asg017/sqlite-vec) - SQLite vector extension
- [Rig](https://github.com/0xPlaygrounds/rig) - Upstream Rust implementation
- [Crystal SQLite3](https://github.com/crystal-lang/crystal-sqlite3) - Database shard
- [Crystal DB](https://github.com/crystal-lang/crystal-db) - Database abstraction