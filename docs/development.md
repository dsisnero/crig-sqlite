# Development

## Getting Started

### Prerequisites

- Crystal 1.19.1 or later
- Git with submodule support
- SQLite development libraries

### Setup

1. Clone the repository:
   ```bash
   git clone --recurse-submodules https://github.com/dsisnero/crig-sqlite.git
   cd crig-sqlite
   ```

2. Install dependencies:
   ```bash
   make install
   ```

3. Run tests:
   ```bash
   make test
   ```

## Development Workflow

### Porting from Rust

1. **Inventory first**: Check `plans/inventory/rust_port_inventory.tsv` for items to port
2. **Test-driven**: Port Rust tests as Crystal specs before implementation
3. **Behavioral parity**: Match upstream Rust behavior exactly before applying Crystal idioms
4. **Quality gates**: Run `make lint` and `make test` before considering work complete

### Code Organization

- `src/`: Crystal source code
- `spec/`: Crystal specs (ported tests)
- `vendor/rig/`: Upstream Rust source (git submodule)
- `plans/inventory/`: Parity tracking manifests
- `docs/`: Documentation

### Running Tests

```bash
# Run all tests
make test

# Run specific test file
crystal spec spec/my_spec.cr

# Run tests with verbose output
crystal spec --verbose
```

### Code Quality

```bash
# Format code
make format

# Lint code
make lint

# Run both format and lint
make format && make lint
```

### Updating Dependencies

```bash
# Update shards
make update

# Clean build artifacts
make clean
```

## Porting Guidelines

### Rust → Crystal Mapping

Follow these patterns when porting Rust code:

| Rust Concept | Crystal Equivalent | Notes |
|---|---|---|
| `struct` | `class` or `struct` | Use `class` for reference semantics |
| `trait` | `module` (mixin) | Implement as modules with abstract methods |
| `Option<T>` | `T?` or `Nil \| T` | Use union types for optional values |
| `Result<T, E>` | Exception or union | Use exceptions for unrecoverable errors |
| `Vec<T>` | `Array(T)` | Crystal arrays are growable |
| `HashMap<K, V>` | `Hash(K, V)` | Crystal hash maps |
| `&[u8]` | `Bytes` (`Slice(UInt8)`) | Use `Bytes` for binary data |

### Error Handling

- Use exceptions (`raise`) for unrecoverable errors
- Use `Result(T, E)` pattern via unions for recoverable errors
- Never use `String` as error type - define proper error enums

### Naming Conventions

- Module names: `CrigSqlite` (PascalCase)
- Method names: `def method_name` (snake_case)
- Constant names: `CONSTANT_NAME` (SCREAMING_SNAKE_CASE)

## Debugging

### Common Issues

1. **Submodule issues**: Run `git submodule update --init --recursive`
2. **Build cache issues**: Run `make clean` then `make install`
3. **Test failures**: Check parity with upstream Rust tests

### SQLite Vec Extension

The upstream implementation depends on the SQLite Vec extension for vector operations. This will need a Crystal equivalent or binding.

## Contributing

See the main README for contribution guidelines.