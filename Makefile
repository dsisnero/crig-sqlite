.PHONY: all build test lint format deps install clean install-extension package

# Try to detect SQLite library path (macOS with Homebrew)
ifeq ($(shell uname -s),Darwin)
    SQLITE_PATH := $(shell brew --prefix sqlite 2>/dev/null || echo "/opt/homebrew/Cellar/sqlite/3.52.0")
    ifeq ($(shell test -d "$(SQLITE_PATH)/lib" && echo yes),yes)
        export LIBRARY_PATH := $(SQLITE_PATH)/lib:$(LIBRARY_PATH)
    endif
endif

all: deps build test

# Build the library
build:
	crystal build src/crig-sqlite.cr --no-codegen

# Run tests
test:
	crystal spec

# Run linter
lint:
	crystal tool format --check src spec
	ameba src spec

# Format code
format:
	crystal tool format src spec

# Install dependencies (shards + native extension)
deps: install install-extension

# Install shards
install:
	shards install

update:
	shards update

# Install the sqlite-vec extension
install-extension:
	@echo "Installing sqlite-vec extension..."
	@bash scripts/install_sqlite_vec.sh

# Clean build artifacts
clean:
	rm -rf .crystal lib .shards

# Package for release
package: deps
	@bash scripts/package.sh