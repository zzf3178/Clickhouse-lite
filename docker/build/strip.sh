#!/bin/bash
# Library dependency filtering and binary stripping script
# Copies only essential libraries and strips debug symbols

set -e

CH_WORKDIR="/clickhouse"
CH_BIN_DIR="${CH_WORKDIR}/usr/bin"
CH_LIB_DIR="${CH_WORKDIR}/usr/lib"

echo "Filtering libraries and stripping binaries..."

# Function to copy library dependencies
copy_libs() {
    local binary="$1"
    local visited=()
    local queue=("$binary")

    while [ ${#queue[@]} -gt 0 ]; do
        local current="${queue[0]}"
        unset queue[0]
        queue=("${queue[@]}")

        if [[ " ${visited[@]} " =~ " ${current} " ]]; then
            continue
        fi
        visited+=("$current")

        # Get list of library dependencies
        local deps=$(ldd "$current" 2>/dev/null | awk '/=>/ {print $3}' | grep -v 'not found')

        for lib in $deps; do
            if [ -f "$lib" ]; then
                local libname=$(basename "$lib")
                if [ ! -f "${CH_LIB_DIR}/${libname}" ]; then
                    echo "Copying library: $libname"
                    cp -L "$lib" "${CH_LIB_DIR}/"
                    queue+=("$lib")
                fi
            fi
        done
    done
}

# Copy dependencies for ClickHouse binaries
echo "Copying ClickHouse binary dependencies..."
for binary in clickhouse-server clickhouse-client; do
    if [ -f "${CH_BIN_DIR}/${binary}" ]; then
        copy_libs "${CH_BIN_DIR}/${binary}"
    fi
done

# Strip binaries
echo "Stripping binaries..."
strip --strip-unneeded ${CH_BIN_DIR}/clickhouse-server 2>/dev/null || true
strip --strip-unneeded ${CH_BIN_DIR}/clickhouse-client 2>/dev/null || true

# Strip libraries
echo "Stripping libraries..."
find ${CH_LIB_DIR} -name "*.so*" -exec strip --strip-debug {} \; 2>/dev/null || true

echo "Library filtering and stripping completed!"
