#!/bin/bash
# Download script for SQLite Vec extension

set -e

# Determine platform
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

# Map architecture names
case "$ARCH" in
    x86_64) ARCH="x86_64" ;;
    arm64) ARCH="aarch64" ;;
    aarch64) ARCH="aarch64" ;;
    *) echo "Unsupported architecture: $ARCH"; exit 1 ;;
esac

# Map OS names
case "$OS" in
    darwin) OS="darwin" ;;
    linux) OS="linux" ;;
    *) echo "Unsupported OS: $OS"; exit 1 ;;
esac

# Determine extension name
case "$OS" in
    darwin) EXT="dylib" ;;
    linux) EXT="so" ;;
esac

# Use version 0.1.9 to match Rust sqlite-vec crate
VERSION="v0.1.9"

# Determine the right filename based on architecture
if [ "$OS" = "darwin" ]; then
  if [ "$ARCH" = "aarch64" ]; then
    FILENAME="sqlite-vec-$VERSION-loadable-macos-aarch64.tar.gz"
  else
    FILENAME="sqlite-vec-$VERSION-loadable-macos-x86_64.tar.gz"
  fi
else
  # For Linux
  if [ "$ARCH" = "aarch64" ]; then
    FILENAME="sqlite-vec-$VERSION-loadable-linux-aarch64.tar.gz"
  else
    FILENAME="sqlite-vec-$VERSION-loadable-linux-x86_64.tar.gz"
  fi
fi

URL="https://github.com/asg017/sqlite-vec/releases/download/$VERSION/$FILENAME"

echo "Downloading SQLite Vec extension for $OS-$ARCH..."
echo "URL: $URL"

# Create lib directory if it doesn't exist
mkdir -p lib

# Download the extension
echo "Downloading $FILENAME..."
if command -v curl >/dev/null 2>&1; then
    curl -L -o "lib/$FILENAME" "$URL"
elif command -v wget >/dev/null 2>&1; then
    wget -O "lib/$FILENAME" "$URL"
else
    echo "Error: Neither curl nor wget found. Please install one of them."
    exit 1
fi

if [ $? -eq 0 ]; then
    echo "✅ Successfully downloaded $FILENAME"

    # Extract the archive
    echo "Extracting $FILENAME..."
    tar -xzf "lib/$FILENAME" -C lib/

    # Look for the .dylib or .so file in the extracted contents
    # The extracted files might be in a subdirectory
    EXTENSION=""
    if [ "$OS" = "darwin" ]; then
        EXTENSION="dylib"
    else
        EXTENSION="so"
    fi

    # Look for the extension file
    if [ -f "lib/vec0.$EXTENSION" ]; then
        echo "✅ Found vec0.$EXTENSION"
        # Create a symlink for backward compatibility
        ln -sf "vec0.$EXTENSION" "lib/vector.$EXTENSION"
    elif [ -f "lib/sqlite-vec-$VERSION-loadable-$OS-$ARCH/vec0.$EXTENSION" ]; then
        echo "✅ Found vec0.$EXTENSION in subdirectory"
        mv "lib/sqlite-vec-$VERSION-loadable-$OS-$ARCH/vec0.$EXTENSION" "lib/"
        rm -rf "lib/sqlite-vec-$VERSION-loadable-$OS-$ARCH"
        # Create a symlink for backward compatibility
        ln -sf "vec0.$EXTENSION" "lib/vector.$EXTENSION"
    else
        echo "⚠️  Could not find vec0.$EXTENSION in extracted files"
        echo "Looking for .$EXTENSION files..."
        find lib/ -name "*.$EXTENSION" -type f | head -5
        # Try to find any extension file
        for file in $(find lib/ -name "*.$EXTENSION" -type f); do
            echo "Found: $file"
            # Use the first .dylib/.so file we find
            mv "$file" "lib/vec0.$EXTENSION"
            ln -sf "vec0.$EXTENSION" "lib/vector.$EXTENSION"
            echo "✅ Using $file as vec0.$EXTENSION"
            break
        done
    fi

    echo ""
    echo "To use the extension:"
    echo "1. Set environment variable:"
    echo "   export SQLITE_VEC_PATH=\"$(pwd)/lib/vec0.$EXTENSION\""
    echo "   or export SQLITE_VEC_PATH=\"$(pwd)/lib/vector.$EXTENSION\" (symlink)"
    echo ""
    echo "2. Or copy to a standard location:"
    echo "   sudo cp lib/vec0.$EXTENSION /usr/local/lib/"
else
    echo "❌ Failed to download extension"
    exit 1
fi