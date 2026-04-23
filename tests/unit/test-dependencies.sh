#!/bin/bash
# Library dependency verification test
# Verifies essential libraries are present and loaded

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"

echo "=== Library Dependency Verification ==="
echo "Image: $IMAGE_NAME"
echo ""

# Function to check library presence
check_library() {
    local lib_name=$1
    local lib_path=$2
    local required=$3  # true/false

    echo -n "Checking $lib_name: "

    if docker run --rm $IMAGE_NAME test -f "$lib_path"; then
        if [ "$required" = "true" ]; then
            echo "✓ PRESENT (required)"
        else
            echo "✓ PRESENT"
        fi
    else
        if [ "$required" = "true" ]; then
            echo "❌ MISSING (required) - FAIL"
            return 1
        else
            echo "✗ MISSING (optional)"
        fi
    fi
    return 0
}

# Function to verify binary dependencies
check_binary_dependencies() {
    local binary=$1
    echo ""
    echo "Verifying dependencies for $binary..."

    # Run ldd and check for missing libraries
    local missing=$(docker run --rm $IMAGE_NAME ldd "$binary" 2>&1 | grep "not found" || true)

    if [ -z "$missing" ]; then
        echo "  ✓ All dependencies resolved"
        return 0
    else
        echo "  ❌ FAIL: Missing dependencies:"
        echo "$missing" | sed 's/^/    /'
        return 1
    fi
}

FAILURES=0

# Test 1: Constitution-mandated libraries (jemalloc, zstd, lz4)
echo "=== Constitution-Mandated Libraries ==="

check_library "jemalloc" "/usr/lib/libjemalloc.so.2" "true" || FAILURES=$((FAILURES + 1))
check_library "zstd" "/usr/lib/libzstd.so.1" "true" || FAILURES=$((FAILURES + 1))
check_library "lz4" "/usr/lib/liblz4.so.1" "true" || FAILURES=$((FAILURES + 1))

echo ""

# Test 2: Essential system libraries
echo "=== Essential System Libraries ==="

check_library "libstdc++" "/usr/lib/libstdc++.so.6" "true" || FAILURES=$((FAILURES + 1))
check_library "libgcc" "/usr/lib/libgcc_s.so.1" "true" || FAILURES=$((FAILURES + 1))
check_library "libssl" "/usr/lib/libssl.so.3" "true" || FAILURES=$((FAILURES + 1))
check_library "libcrypto" "/usr/lib/libcrypto.so.3" "true" || FAILURES=$((FAILURES + 1))

echo ""

# Test 3: ClickHouse-specific libraries
echo "=== ClickHouse-Specific Libraries ==="

check_library "libclickhouse_common" "/usr/lib/libclickhouse_common.so" "true" || FAILURES=$((FAILURES + 1))
check_library "libclickhouse_io" "/usr/lib/libclickhouse_io.so" "true" || FAILURES=$((FAILURES + 1))
check_library "libclickhouse_server" "/usr/lib/libclickhouse_server.so" "true" || FAILURES=$((FAILURES + 1))
check_library "libclickhouse_client" "/usr/lib/libclickhouse_client.so" "true" || FAILURES=$((FAILURES + 1))

echo ""

# Test 4: Verify clickhouse-server dependencies
echo "=== Binary Dependency Verification ==="

check_binary_dependencies "/usr/bin/clickhouse-server" || FAILURES=$((FAILURES + 1))
check_binary_dependencies "/usr/bin/clickhouse-client" || FAILURES=$((FAILURES + 1))

echo ""

# Test 5: Verify jemalloc is loaded at runtime
echo "=== Runtime jemalloc Verification ==="

echo "Checking if jemalloc is preloaded..."

# Check LD_PRELOAD environment variable
if docker run --rm $IMAGE_NAME sh -c 'echo $LD_PRELOAD' | grep -q "libjemalloc"; then
    echo "  ✓ LD_PRELOAD configured to load jemalloc"
else
    echo "  ❌ FAIL: LD_PRELOAD not configured for jemalloc"
    FAILURES=$((FAILURES + 1))
fi

echo ""

# Test 6: Verify vectorization is compiled in
echo "=== Vectorization Verification ==="

echo "Checking if vectorization (AVX/SSE) is compiled in binaries..."

VECTORIZATION_FOUND=0

# Check clickhouse-server for AVX2 instructions
echo -n "Checking clickhouse-server: "
if docker run --rm $IMAGE_NAME objdump -d /usr/bin/clickhouse-server 2>/dev/null | grep -q "avx2"; then
    echo "✓ AVX2 vectorization detected"
    VECTORIZATION_FOUND=1
elif docker run --rm $IMAGE_NAME objdump -d /usr/bin/clickhouse-server 2>/dev/null | grep -q "sse4_2"; then
    echo "✓ SSE4.2 vectorization detected"
    VECTORIZATION_FOUND=1
else
    echo "⚠️  WARNING: No obvious vectorization instructions detected"
    echo "     (may be using fallback or platform-specific instructions)"
fi

# Check clickhouse-client for AVX2 instructions
echo -n "Checking clickhouse-client: "
if docker run --rm $IMAGE_NAME objdump -d /usr/bin/clickhouse-client 2>/dev/null | grep -q "avx2"; then
    echo "✓ AVX2 vectorization detected"
    VECTORIZATION_FOUND=1
elif docker run --rm $IMAGE_NAME objdump -d /usr/bin/clickhouse-client 2>/dev/null | grep -q "sse4_2"; then
    echo "✓ SSE4.2 vectorization detected"
    VECTORIZATION_FOUND=1
else
    echo "⚠️  WARNING: No obvious vectorization instructions detected"
fi

echo ""

# Summary
echo "=== Test Summary ==="

if [ $FAILURES -eq 0 ]; then
    echo "✓ PASS: All dependency tests passed"
    echo ""
    echo "Constitution-mandated libraries verified:"
    echo "  ✓ jemalloc (memory allocator)"
    echo "  ✓ zstd (compression)"
    echo "  ✓ lz4 (compression)"
    echo ""
    exit 0
else
    echo "❌ FAIL: $FAILURES dependency test(s) failed"
    exit 1
fi
