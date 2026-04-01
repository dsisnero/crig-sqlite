#!/bin/bash
# Install sqlite-vec extension for crig-sqlite
# Automatically downloads the correct pre-built extension for the current platform

set -e

echo "Installing sqlite-vec extension for crig-sqlite..."

# Create lib directory if it doesn't exist
mkdir -p lib

# Determine platform
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

echo "Detected platform: $OS-$ARCH"

# Map platform to download URL
VERSION="0.1.9"
BASE_URL="https://github.com/asg017/sqlite-vec/releases/download/v$VERSION"

case "$OS" in
    darwin)
        if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
            EXTENSION="sqlite-vec-$VERSION-loadable-macos-aarch64.tar.gz"
        else
            EXTENSION="sqlite-vec-$VERSION-loadable-macos-x86_64.tar.gz"
        fi
        ;;
    linux)
        if [ "$ARCH" = "aarch64" ] || [ "$ARCH" = "arm64" ]; then
            EXTENSION="sqlite-vec-$VERSION-loadable-linux-aarch64.tar.gz"
        else
            EXTENSION="sqlite-vec-$VERSION-loadable-linux-x86_64.tar.gz"
        fi
        ;;
    *)
        echo "Unsupported OS: $OS"
        echo "Please compile sqlite-vec manually: ./scripts/compile_sqlite_vec.sh"
        exit 1
        ;;
esac

DOWNLOAD_URL="$BASE_URL/$EXTENSION"
TARGET_FILE="lib/vec0.$([ "$OS" = "darwin" ] && echo "dylib" || echo "so")"

echo "Downloading $EXTENSION..."
curl -L -o /tmp/sqlite-vec.tar.gz "$DOWNLOAD_URL"

echo "Extracting..."
tar -xzf /tmp/sqlite-vec.tar.gz -C lib/

# Rename if needed
if [ -f "lib/vec0.dylib" ] && [ "$TARGET_FILE" != "lib/vec0.dylib" ]; then
    mv lib/vec0.dylib "$TARGET_FILE"
elif [ -f "lib/vec0.so" ] && [ "$TARGET_FILE" != "lib/vec0.so" ]; then
    mv lib/vec0.so "$TARGET_FILE"
fi

echo "✅ sqlite-vec extension installed to $TARGET_FILE"
echo ""
echo "To use:"
echo "1. Add crig-sqlite to your shard.yml"
echo "2. Run 'shards install'"
echo "3. Use CrigSqlite::Extensions.open_with_vec() in your code"
echo ""
echo "Example:"
echo "  db, loaded = CrigSqlite::Extensions.open_with_vec(\":memory:\")"
echo "  if loaded"
echo "    puts \"Extension loaded successfully!\""
echo "  else"
echo "    puts \"Failed to load extension\""
echo "  end"