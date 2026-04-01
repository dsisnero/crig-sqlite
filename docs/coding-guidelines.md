# Coding Guidelines

## Source of Truth

**Upstream Rust implementation is the source of truth** for all behavioral decisions.

- Match upstream behavior exactly, then apply Crystal idioms
- Preserve parameter order, edge cases, and invalid-input outcomes
- Port upstream tests as Crystal specs before implementation

## Code Style

### Formatting

- Use `crystal tool format` for consistent formatting
- Follow Crystal community style guidelines
- Line length: 80 characters maximum

### Naming

- Module names: `CrigSqlite` (PascalCase)
- Method names: `def method_name` (snake_case)
- Constant names: `CONSTANT_NAME` (SCREAMING_SNAKE_CASE)
- Variable names: `variable_name` (snake_case)
- Type parameter names: `T`, `U`, `V` (single uppercase letters)

### Comments

- Comments should explain "why", not "what"
- Document non-obvious behavior or decisions
- Include upstream references when applicable
- Use Crystal doc comments (`///`) for public API

Example:
```crystal
# Bad - explains what
# Increment counter by one
counter += 1

# Good - explains why
# Rate limiting resets at midnight UTC, so we need the day boundary
let boundary = timestamp.truncate_to_day()
```

## Error Handling

### Principles

- Use exceptions (`raise`) for unrecoverable errors
- Use `Result(T, E)` pattern via unions for recoverable errors
- Never use `String` as error type - define proper error enums
- Match upstream Rust error semantics exactly

### Error Types

Define proper error enums:

```crystal
# Good
enum SqliteError
  ConnectionFailed
  QueryFailed(String)
  InvalidData
end

# Bad - using String as error type
def do_thing : String | Nil  # NO
```

### Error Propagation

```crystal
# Good - using exceptions for unrecoverable errors
def connect!(url : String) : Connection
  conn = Connection.new(url)
  raise SqliteError::ConnectionFailed.new("Failed to connect") unless conn.connected?
  conn
end

# Good - using unions for recoverable errors
def query(sql : String) : QueryResult | SqliteError
  result = execute_query(sql)
  return SqliteError::QueryFailed.new("Query failed") if result.nil?
  result
end

# Bad - using .unwrap() or .expect() on fallible operations
def bad_example : Connection
  Connection.new(url).unwrap  # NO
end
```

## Testing

### Test Organization

- Port upstream Rust tests as Crystal specs in `spec/`
- Maintain test fixtures/golden outputs from upstream
- Group related tests in describe blocks
- Use meaningful test names

### Test Patterns

```crystal
describe "SqliteVectorStore" do
  it "creates a new vector store" do
    store = SqliteVectorStore.new(":memory:")
    store.should_not be_nil
  end

  it "raises error on invalid path" do
    expect_raises(SqliteError::ConnectionFailed) do
      SqliteVectorStore.new("/invalid/path")
    end
  end
end
```

### Characterization Tests

If upstream has no tests, create characterization specs from observable behavior:

```crystal
# Characterization test for inferred behavior
it "handles empty vector search" do
  # Based on upstream Rust behavior observation
  results = store.top_n(VectorSearchRequest.new([]))
  results.should be_empty
end
```

## Porting Patterns

### Rust → Crystal Translation

| Rust Pattern | Crystal Equivalent | Notes |
|---|---|---|
| `struct Foo { x: i32 }` | `struct Foo; def initialize(@x : Int32); end` | Value semantics |
| `impl Foo { fn new() -> Self }` | `def self.new : self` | Factory method |
| `trait Bar { fn method(&self); }` | `module Bar; abstract def method; end` | Mixin module |
| `Option<T>` | `T?` or `Nil \| T` | Union type |
| `Result<T, E>` | `T \| E` or exception | Match upstream semantics |
| `Vec<T>` | `Array(T)` | Growable array |
| `HashMap<K, V>` | `Hash(K, V)` | Hash map |
| `&[u8]` | `Bytes` (`Slice(UInt8)`) | Binary data |

### Numeric Types

Use explicit numeric widths where behavior depends on signedness/range:

```crystal
# Match Rust u8, i32, etc.
U8_MAX = 255_u8
I32_MIN = -2147483648_i32
```

### Binary Data

Use `Bytes` (`Slice(UInt8)`) for binary semantics:

```crystal
# Good - using Bytes for binary data
def process_data(data : Bytes) : Bytes
  # Process binary data
end

# Bad - using String for binary data
def process_data(data : String) : String  # NO - String is for text
```

## Dependencies

- Add dependencies only when required for upstream parity
- Document why each dependency is needed relative to upstream
- Use `find-crystal-shards` skill for dependency selection decisions

## Quality Gates

All changes must pass:

```bash
make format    # crystal tool format --check src spec
make lint      # crystal tool format --check src spec && ameba src spec
make test      # crystal spec
```

## Commit Messages

Follow conventional commits format:
- `feat: ` for new features/ported functionality
- `fix: ` for bug fixes
- `docs: ` for documentation changes
- `test: ` for test additions/modifications
- `chore: ` for maintenance tasks

Include upstream reference in commit body when applicable:
```
Port: Implements VectorStoreIndex trait

Upstream source: rig-integrations/rig-sqlite/src/lib.rs
Upstream commit: 0b2cc0817be5b60d8c843de2ab7529f575442cd8
```