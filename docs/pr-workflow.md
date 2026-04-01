# Pull Request Workflow

## Overview

This document outlines the workflow for contributing changes to crig-sqlite via pull requests (PRs). The process emphasizes behavioral parity with upstream Rust implementation and quality gate enforcement.

## PR Creation Process

### Before Creating a PR

1. **Ensure parity inventory is updated**:
   ```bash
   ./scripts/check_port_inventory.sh . plans/inventory/rust_port_inventory.tsv vendor/rig rust
   ./scripts/check_source_parity.sh . plans/inventory/rust_source_parity.tsv vendor/rig rust
   ./scripts/check_test_parity.sh . plans/inventory/rust_test_parity.tsv vendor/rig rust
   ```

2. **Run quality gates**:
   ```bash
   make format
   make lint
   make test
   ```

3. **Verify upstream reference**:
   - Include upstream commit hash in PR description
   - Reference upstream source files changed
   - Note any behavioral deviations

### PR Title Format

Use conventional commits format:
- `feat: ` for new features/ported functionality
- `fix: ` for bug fixes
- `docs: ` for documentation changes
- `test: ` for test additions/modifications
- `chore: ` for maintenance tasks

Examples:
```
feat: Port SqliteVectorStore struct
fix: Handle null values in filter conditions
test: Add integration tests for vector search
```

### PR Description Template

```markdown
## Summary
Brief description of changes (1-3 bullet points).

## Upstream Reference
- **Source**: `vendor/rig/rig-integrations/rig-sqlite/` (path to changed files)
- **Commit**: `0b2cc0817be5b60d8c843de2ab7529f575442cd8` (rig-vertexai-v0.3.2-12-g0b2cc081)
- **Changes ported**: List specific Rust changes ported

## Parity Status
- [ ] Inventory updated (`plans/inventory/rust_port_inventory.tsv`)
- [ ] Tests ported (if applicable)
- [ ] Behavioral parity verified
- [ ] Quality gates passed (`make format`, `make lint`, `make test`)

## Testing
- [ ] Unit tests added/updated
- [ ] Integration tests pass
- [ ] No regression in existing tests

## Notes
Any deviations from upstream behavior or Crystal-specific considerations.
```

## Code Review Process

### Reviewer Checklist

Reviewers should verify:

1. **Behavioral parity**:
   - Changes match upstream Rust behavior
   - Edge cases handled identically
   - Error semantics preserved

2. **Code quality**:
   - Follows Crystal coding guidelines
   - Proper error handling (no `String` error types)
   - No `.unwrap()` or `.expect()` on fallible operations
   - Comments explain "why", not "what"

3. **Testing**:
   - Tests ported from upstream where applicable
   - New tests added for new functionality
   - Test coverage maintained

4. **Documentation**:
   - API documentation updated
   - README updated if needed
   - Parity inventory updated

5. **Dependencies**:
   - New dependencies justified for upstream parity
   - Version constraints appropriate

### Review Comments

When requesting changes:
- Reference specific code locations (`file:line`)
- Explain why change is needed
- Suggest specific fixes when possible
- Reference upstream behavior when applicable

Example:
```
In `src/sqlite_vector_store.cr:45`, the error handling should match upstream Rust behavior.
Upstream returns `SqliteError::ConnectionFailed` for invalid paths, not a generic exception.
```

## PR Approval Criteria

A PR can be approved when:

1. **All quality gates pass**:
   ```bash
   make format    # No formatting issues
   make lint      # No linting issues
   make test      # All tests pass
   ```

2. **Parity verified**:
   - Inventory checks pass
   - Source parity checks pass
   - Test parity checks pass

3. **Code review complete**:
   - All reviewer comments addressed
   - No outstanding questions
   - Consensus on approach

4. **Documentation updated**:
   - API docs reflect changes
   - README updated if public API changed
   - Examples work with new changes

## Merge Process

### Before Merging

1. **Rebase on main**:
   ```bash
   git fetch origin
   git rebase origin/main
   ```

2. **Final verification**:
   ```bash
   make format
   make lint
   make test
   ```

3. **Update CHANGELOG.md** (if applicable):
   - Add entry under "Unreleased" section
   - Follow keepachangelog.com format
   - Link to PR

### Merge Strategy

- Use "Squash and merge" for feature branches
- Use "Rebase and merge" for cleanup/refactor PRs
- Preserve conventional commit format in squash messages

### After Merging

1. **Update parity inventory status**:
   - Mark items as `ported` in `rust_port_inventory.tsv`
   - Update `crystal_refs` with implemented locations

2. **Run adversarial verification** (optional but recommended):
   ```bash
   ./scripts/verify_parity_adversarial.sh . vendor/rig rust \
     'crystal spec' \
     'cargo test --manifest-path vendor/rig/rig-integrations/rig-sqlite/Cargo.toml'
   ```

## Special Cases

### Breaking Changes

If PR includes breaking changes:

1. **Clearly mark in PR title**: `feat!: Breaking change description`
2. **Explain migration path** in PR description
3. **Update version** in `shard.yml` following semver
4. **Add upgrade notes** to README

### Upstream Updates

When porting upstream changes:

1. **Reference upstream PR/commit** in description
2. **Note any Crystal-specific adaptations**
3. **Verify behavioral parity** with updated upstream

### Bug Fixes

For bug fixes:

1. **Reproduce upstream bug** if applicable
2. **Show fix matches upstream** (if upstream has fix)
3. **Add regression test** to prevent recurrence

## CI/CD Integration

### GitHub Actions

PRs should trigger:
- Format check
- Lint check
- Test suite
- Parity verification (optional)

### Required Status Checks

Before merge, these must pass:
- `format` (Crystal formatter)
- `lint` (Ameba)
- `test` (Crystal spec)
- `inventory-check` (parity inventory)

## Troubleshooting

### Common Issues

1. **CI fails but local passes**:
   - Check Crystal version compatibility
   - Verify SQLite availability in CI
   - Check submodule initialization

2. **Parity check failures**:
   - Update inventory with correct status
   - Run `./scripts/ensure_parity_plan.sh` to refresh manifests
   - Verify upstream source path

3. **Merge conflicts**:
   - Rebase on latest main
   - Resolve conflicts preserving upstream parity
   - Re-run quality gates after resolution

### Getting Help

If stuck:
1. Check upstream Rust implementation for guidance
2. Review `AGENTS.md` for porting principles
3. Consult parity inventory for implementation status
4. Ask for specific review on unclear areas