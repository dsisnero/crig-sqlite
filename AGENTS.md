# AGENTS.md

Guidelines for AI coding agents contributing to crig-sqlite.

## Source of Truth

**Upstream Rust implementation is the source of truth** for all behavioral decisions.

- **Repository**: https://github.com/0xPlaygrounds/rig.git
- **Submodule location**: `vendor/rig`
- **Current upstream ref**: `0b2cc0817be5b60d8c843de2ab7529f575442cd8` (rig-vertexai-v0.3.2-12-g0b2cc081)
- **Target code path**: `vendor/rig/rig-integrations/rig-sqlite/`

## Porting Principles

1. **Behavioral parity first**: Match upstream behavior exactly, then apply Crystal idioms
2. **Test-driven porting**: Port upstream tests as Crystal specs before implementation
3. **Inventory tracking**: All porting work must be tracked in `plans/inventory/` manifests
4. **Quality gates**: All changes must pass `make lint` and `make test`

## Workflow

### For New Porting Work

1. **Inventory first**: Use `cross-language-crystal-parity` skill to bootstrap/validate parity plan
2. **Implement against inventory**: Work from `plans/inventory/*_port_inventory.tsv` items
3. **Update status**: Mark inventory items as `implemented`, `tested`, `verified`
4. **Verify parity**: Use `cross-language-crystal-parity` for adversarial verification

### For Bug Fixes/Enhancements

1. **Check upstream**: Verify if issue exists in upstream Rust code
2. **Port fix**: If upstream has fix, port it maintaining behavioral parity
3. **Document deviation**: If Crystal-specific fix needed, document why and upstream issue

## Quality Gates

Run these commands before considering work complete:

```bash
make format    # crystal tool format --check src spec
make lint      # crystal tool format --check src spec && ameba src spec
make test      # crystal spec
```

## Crystal-Specific Guidelines

### Go/Rust → Crystal Mapping

| Rust | Crystal |
|---|---|
| `struct` | `struct` or `class` |
| `impl` | `def` methods |
| `trait` | `module` (as mixin) |
| `Option<T>` | `T?` or `Nil | T` |
| `Result<T, E>` | exception or `T | E` union |
| `Vec<T>` | `Array(T)` |
| `HashMap<K, V>` | `Hash(K, V)` |
| `String` | `String` |
| `&[u8]` | `Bytes` (`Slice(UInt8)`) |

### Error Handling

- Use exceptions (`raise`) for unrecoverable errors
- Use `Result(T, E)` pattern via unions for recoverable errors
- Never use `String` as error type - define proper error enums

### Naming Conventions

- Module names: `CrigSqlite` (PascalCase)
- Method names: `def method_name` (snake_case)
- Constant names: `CONSTANT_NAME` (SCREAMING_SNAKE_CASE)

## Dependencies

- Add dependencies only when required for upstream parity
- Use `find-crystal-shards` skill for dependency selection decisions
- Document why each dependency is needed relative to upstream

## Testing

- Port upstream Rust tests as Crystal specs in `spec/`
- Maintain test fixtures/golden outputs from upstream
- Add characterization specs for behavior not covered by upstream tests

## Documentation

- Update `README.md` with port status and any Crystal-specific notes
- Document API differences between Rust and Crystal versions
- Include examples showing Crystal usage patterns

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

## Related Skills

- `porting-to-crystal`: Default implementation workflow
- `cross-language-crystal-parity`: Inventory/drift tracking for Rust upstream
- `find-crystal-shards`: Crystal dependency selection
- `crystal-shard-lib-patch`: Local shard modifications with upstream issue tracking