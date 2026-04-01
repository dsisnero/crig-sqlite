#!/bin/bash
# Package crig-sqlite for release

set -e

VERSION=$(grep "version:" shard.yml | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'")
echo "Packaging crig-sqlite version $VERSION..."

# Determine platform
OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

# Normalize arch names
case "$ARCH" in
    arm64|aarch64)
        ARCH="aarch64"
        ;;
    x86_64|amd64)
        ARCH="x86_64"
        ;;
esac

PLATFORM="$OS-$ARCH"
PACKAGE_NAME="crig-sqlite-$VERSION-$PLATFORM"

echo "Platform: $PLATFORM"
echo "Package: $PACKAGE_NAME"

# Create package directory
mkdir -p dist/$PACKAGE_NAME
rm -rf dist/$PACKAGE_NAME/*

# Copy source files
echo "Copying source files..."
cp -r src dist/$PACKAGE_NAME/
cp shard.yml dist/$PACKAGE_NAME/
cp LICENSE dist/$PACKAGE_NAME/ 2>/dev/null || true
cp README.md dist/$PACKAGE_NAME/

# Copy the extension
echo "Copying sqlite-vec extension..."
mkdir -p dist/$PACKAGE_NAME/lib
EXTENSION_NAME="vec0.$([ "$OS" = "darwin" ] && echo "dylib" || echo "so")"
if [ -f "lib/$EXTENSION_NAME" ]; then
    cp "lib/$EXTENSION_NAME" "dist/$PACKAGE_NAME/lib/"
    echo "  ✅ Copied $EXTENSION_NAME"
else
    echo "  ⚠️  Extension not found, run 'make install-extension' first"
fi

# Create installation script
cat > dist/$PACKAGE_NAME/install.sh << 'INSTALLSCRIPT'
#!/bin/bash
# crig-sqlite installer
# Usage: ./install.sh

set -e

echo "Installing crig-sqlite..."

# Copy extension to lib directory
LIB_DIR="$(pwd)/lib"
if [ -f "lib/vec0.dylib" ]; then
    echo "✅ Extension already installed (macOS)"
elif [ -f "lib/vec0.so" ]; then
    echo "✅ Extension already installed (Linux)"
else
    echo "⚠️  No extension found. You may need to run 'make install-extension'"
fi

echo ""
echo "crig-sqlite is ready to use!"
echo ""
echo "Add to your shard.yml:"
echo "  dependencies:"
echo "    crig-sqlite:"
echo "      path: $(pwd)"
echo ""
echo "Then run: shards install"
echo ""
echo "Usage example:"
echo '  require "crig-sqlite"'
echo '  db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")'
INSTALLSCRIPT
chmod +x dist/$PACKAGE_NAME/install.sh

# Create package README
cat > dist/$PACKAGE_NAME/README-PACKAGE.md << READMEEOF
# crig-sqlite $VERSION ($PLATFORM)

This package includes:
- crig-sqlite Crystal library
- Pre-compiled sqlite-vec extension for $PLATFORM

## Quick Start

1. Add to your shard.yml:
\`\`\`yaml
dependencies:
  crig-sqlite:
    path: /path/to/crig-sqlite-$VERSION-$PLATFORM
\`\`\`

2. Run \`shards install\`

3. Use in your code:
\`\`\`crystal
require "crig-sqlite"

db, loaded = CrigSqlite::Extensions.open_with_vec(":memory:")
if loaded
  puts "Vector search is ready!"
else
  puts "Failed to load extension"
end
\`\`\`

## System Requirements

- Crystal >= 1.19.1
- SQLite 3.x with extension loading enabled
  - macOS: Use Homebrew SQLite (\`brew install sqlite\`)
  - Linux: System SQLite should work

## Troubleshooting

If the extension fails to load:

1. Check that SQLite has extension loading enabled:
   \`crystal eval 'require "sqlite3"; puts "OK"'\`

2. Try setting the extension path manually:
   \`export SQLITE_VEC_PATH=/path/to/vec0.dylib\`

3. Reinstall the extension:
   \`make install-extension\`
READMEEOF

# Create tarball
echo "Creating tarball..."
cd dist
tar -czf $PACKAGE_NAME.tar.gz $PACKAGE_NAME
cd ..

echo ""
echo "✅ Package created: dist/$PACKAGE_NAME.tar.gz"
echo ""
echo "Contents:"
ls -la dist/$PACKAGE_NAME/
echo ""
echo "Tarball size:"
ls -lh dist/$PACKAGE_NAME.tar.gz | awk '{print $5}'