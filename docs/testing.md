# Testing

## Overview

Testing in crig-sqlite follows a test-driven porting approach where upstream Rust tests are ported as Crystal specs before implementation.

## Test Structure

### Directory Layout

```
spec/
├── integration/          # Integration tests (ported from Rust tests/)
├── unit/                # Unit tests
├── fixtures/            # Test fixtures from upstream
└── spec_helper.cr      # Test setup and helpers
```

### Test Naming

- Use `_spec.cr` suffix for test files
- Match upstream Rust test file names where possible
- Use descriptive test names that explain the behavior being tested

## Porting Rust Tests

### Test Translation Patterns

| Rust Test Pattern | Crystal Spec Equivalent |
|---|---|
| `#[test]` | `it "description" do ... end` |
| `#[should_panic]` | `expect_raises(ErrorType) do ... end` |
| `assert!(condition)` | `condition.should be_true` |
| `assert_eq!(a, b)` | `a.should eq(b)` |
| `assert_ne!(a, b)` | `a.should_not eq(b)` |
| `#[tokio::test]` | `it "description" do ... end` (async) |

### Example: Rust → Crystal Test Port

**Rust test:**
```rust
#[test]
fn test_vector_store_creation() {
    let store = SqliteVectorStore::new(":memory:");
    assert!(store.is_ok());
}
```

**Crystal spec:**
```crystal
it "creates vector store in memory" do
  store = SqliteVectorStore.new(":memory:")
  store.should_not be_nil
end
```

### Async Tests

For async Rust tests using `#[tokio::test]`:

```crystal
it "handles async operations" do
  store = SqliteVectorStore.new(":memory:")
  result = store.async_operation.await
  result.should be_true
end
```

## Test Fixtures

### Maintaining Upstream Fixtures

- Copy test fixtures from `vendor/rig/rig-integrations/rig-sqlite/tests/fixtures/`
- Preserve fixture structure and content exactly
- Update paths to work with Crystal test runner

### Golden Outputs

For tests with expected outputs (golden tests):

1. Copy golden outputs from upstream
2. Store in `spec/fixtures/golden/`
3. Compare actual output with golden file in tests

```crystal
it "produces expected output" do
  result = compute_something
  expected = File.read("spec/fixtures/golden/expected_output.txt")
  result.should eq(expected)
end
```

## Test Categories

### Unit Tests

- Test individual functions and methods
- Isolate dependencies with mocks/stubs when needed
- Focus on specific behavior

### Integration Tests

- Test interactions between components
- Use real SQLite database (in-memory for tests)
- Port Rust integration tests from `tests/` directory

### Characterization Tests

When upstream has no tests, create characterization specs:

```crystal
describe "SqliteVectorStore behavior" do
  # Based on observed upstream behavior
  it "returns empty results for empty search" do
    store = SqliteVectorStore.new(":memory:")
    results = store.search([])
    results.should be_empty
  end

  # Mark as characterization test
  it "[characterization] handles null values in filter" do
    # Test behavior inferred from upstream code
  end
end
```

## Test Setup and Teardown

### Database Setup

Use in-memory SQLite databases for tests:

```crystal
describe SqliteVectorStore do
  before_each do
    @store = SqliteVectorStore.new(":memory:")
  end

  after_each do
    @store.close
  end

  it "works with fresh database" do
    # Test code here
  end
end
```

### Fixture Loading

```crystal
def load_fixture(name : String) : String
  File.read(File.join(__DIR__, "fixtures", name))
end

it "loads test data" do
  data = load_fixture("test_data.json")
  data.should_not be_empty
end
```

## Running Tests

### Basic Test Execution

```bash
# Run all tests
make test

# Run specific test file
crystal spec spec/unit/sqlite_vector_store_spec.cr

# Run tests with verbose output
crystal spec --verbose

# Run tests with fail-fast
crystal spec --fail-fast
```

### Test Coverage

```bash
# Generate coverage report (if configured)
crystal spec --coverage
```

### Continuous Integration

Tests should pass in CI environment:
- SQLite available
- Crystal 1.19.1 or later
- All dependencies installed

## Test Maintenance

### Updating Tests for Upstream Changes

When upstream Rust tests change:

1. Update the corresponding Crystal spec
2. Update test fixtures if needed
3. Verify tests still pass
4. Update parity inventory status

### Adding New Tests

For new functionality:

1. Add Crystal spec matching Rust test structure
2. Include upstream test reference in comments
3. Update `rust_test_parity.tsv` inventory

### Test Debugging

Common issues and solutions:

1. **Test fails after upstream update**: Check if behavior changed in upstream
2. **Fixture not found**: Verify fixture path and content
3. **Async test hangs**: Check async/await patterns match Rust semantics
4. **Database issues**: Use `:memory:` database for isolation

## Best Practices

### Test Independence

- Each test should be independent
- Clean up test data after each test
- Use unique database names or in-memory databases

### Test Readability

- Use descriptive test names
- Group related tests in describe blocks
- Include comments explaining test purpose
- Keep tests focused on one behavior

### Performance

- Use in-memory databases for speed
- Avoid expensive setup in before_each
- Consider test parallelization where safe

### Parity Verification

- Regularly run parity checks: `./scripts/check_test_parity.sh`
- Update test inventory as tests are ported
- Verify test outputs match upstream expectations