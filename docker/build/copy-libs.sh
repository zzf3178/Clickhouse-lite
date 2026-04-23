#!/bin/sh
# Library Dependency Copying Script
# Copies essential libraries and their dependencies using ldd

set -e

BINARY_DIR="/output/stage/usr/bin"
LIB_DIR="/output/stage/usr/lib"

echo "========================================"
echo "  Library Copying"
echo "========================================"
echo ""

# ============================================================================
# Function: Copy library and its dependencies
# ============================================================================
copy_lib_with_deps() {
    local lib_path="$1"
    local lib_name=$(basename "$lib_path")
    local target_lib="${LIB_DIR}/${lib_name}"

    # Skip if library is a system link
    if [[ "$lib_path" =~ ^/lib64/ ]] || [[ "$lib_path" =~ ^/usr/lib/ ]]; then
        echo "  → Skipping system library: $lib_path"
        return
    fi

    # Skip if library is already copied
    if [ -f "$target_lib" ]; then
        echo "  ✓ Already exists: $lib_name"
        return
    fi

    echo "  → Copying: $lib_name"
    cp -L "$lib_path" "$target_lib"

    # Recursively copy dependencies of this library
    local deps=$(ldd "$lib_path" 2>/dev/null | awk '{print $1}' | grep -v "not found" | grep -v "linux-vdso.so")
    for dep in $deps; do
        copy_lib_with_deps "$dep"
    done
}

# ============================================================================
# Process each ClickHouse binary
# ============================================================================
echo "Processing binaries and copying essential libraries..."
echo ""

for binary in clickhouse-server clickhouse-client clickhouse-local; do
    if [ -f "${BINARY_DIR}/${binary}" ]; then
        echo "Binary: ${binary}"

        # Get direct dependencies
        local deps=$(ldd "${BINARY_DIR}/${binary}" 2>/dev/null | awk '{print $1}' | grep -v "not found" | grep -v "linux-vdso.so")

        # Copy each dependency
        for dep in $deps; do
            copy_lib_with_deps "$dep"
        done
    fi
done

echo ""
echo "Library copying complete!"

# Show summary
echo ""
echo "Copied libraries:"
ls -lh ${LIB_DIR}
