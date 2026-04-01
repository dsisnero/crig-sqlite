#!/bin/bash
# Compile sqlite-vec from amalgamation source

set -e

echo "Compiling sqlite-vec extension from source..."

# Create build directory
mkdir -p build/sqlite-vec
cd build/sqlite-vec

# Download amalgamation
VERSION="0.1.9"
URL="https://github.com/asg017/sqlite-vec/releases/download/v$VERSION/sqlite-vec-$VERSION-amalgamation.tar.gz"

echo "Downloading sqlite-vec amalgamation $VERSION..."
curl -L -o sqlite-vec.tar.gz "$URL"

echo "Extracting..."
tar -xzf sqlite-vec.tar.gz

echo "Compiling sqlite-vec extension..."
# Compile with SQLite headers
# We need to find SQLite headers
SQLITE_INCLUDE=""
if [ -f "/opt/homebrew/Cellar/sqlite/3.52.0/include/sqlite3.h" ]; then
    SQLITE_INCLUDE="-I/opt/homebrew/Cellar/sqlite/3.52.0/include"
elif [ -f "/usr/include/sqlite3.h" ]; then
    SQLITE_INCLUDE="-I/usr/include"
else
    echo "Error: SQLite headers not found"
    echo "Install SQLite development headers:"
    echo "  brew install sqlite  # macOS"
    echo "  apt-get install libsqlite3-dev  # Ubuntu/Debian"
    exit 1
fi

# Determine platform
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

echo "Compiling for $OS-$ARCH..."

if [ "$OS" = "darwin" ]; then
    # macOS
    # Find SQLite library
    SQLITE_LIB=""
    if [ -f "/opt/homebrew/Cellar/sqlite/3.52.0/lib/libsqlite3.dylib" ]; then
        SQLITE_LIB="/opt/homebrew/Cellar/sqlite/3.52.0/lib/libsqlite3.dylib"
    elif [ -f "/usr/lib/libsqlite3.dylib" ]; then
        SQLITE_LIB="/usr/lib/libsqlite3.dylib"
    else
        echo "Error: SQLite library not found"
        exit 1
    fi

    gcc -fPIC -shared -o vec0.dylib sqlite-vec.c \
        $SQLITE_INCLUDE \
        -DSQLITE_CORE=1 \
        -DSQLITE_VEC_STANDALONE=1 \
        -O2 -Wall \
        $SQLITE_LIB

    # Copy to lib directory
    mkdir -p ../../lib
    cp vec0.dylib ../../lib/
    echo "✅ Compiled vec0.dylib"

elif [ "$OS" = "linux" ]; then
    # Linux
    gcc -fPIC -shared -o vec0.so sqlite-vec.c \
        $SQLITE_INCLUDE \
        -DSQLITE_CORE=1 \
        -DSQLITE_VEC_STANDALONE=1 \
        -O2 -Wall -lm

    # Copy to lib directory
    mkdir -p ../../lib
    cp vec0.so ../../lib/
    echo "✅ Compiled vec0.so"
else
    echo "Unsupported OS: $OS"
    exit 1
fi

echo ""
echo "Extension compiled successfully!"
echo "Location: ../../lib/vec0.$([ "$OS" = "darwin" ] && echo "dylib" || echo "so")"
echo ""
echo "To use:"
echo "export SQLITE_VEC_PATH=\"$(pwd)/../../lib/vec0.$([ "$OS" = "darwin" ] && echo "dylib" || echo "so")\""