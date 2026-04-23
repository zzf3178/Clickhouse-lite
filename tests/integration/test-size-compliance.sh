#!/bin/bash
# Image size compliance test
# Verifies image size is ≤250MB and filesystem is minimal

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"
SIZE_LIMIT_MB=250

echo "=== Image Size Compliance Test ==="
echo "Image: $IMAGE_NAME"
echo "Size limit: ${SIZE_LIMIT_MB}MB"
echo ""

# Get image size in bytes
SIZE_BYTES=$(docker inspect --format='{{.Size}}' "$IMAGE_NAME" 2>/dev/null || echo "0")

if [ "$SIZE_BYTES" = "0" ]; then
    echo "❌ FAIL: Could not determine image size. Is the image built?"
    echo "Try: docker build -t $IMAGE_NAME ."
    exit 1
fi

# Convert to MB
SIZE_MB=$(echo "scale=2; $SIZE_BYTES / 1024 / 1024" | bc)
SIZE_PERCENT=$(echo "scale=1; $SIZE_MB * 100 / $SIZE_LIMIT_MB" | bc)
REMAINING_MB=$(echo "scale=2; $SIZE_LIMIT_MB - $SIZE_MB" | bc)

echo "Image Size Report:"
echo "  Current size: ${SIZE_MB}MB (${SIZE_PERCENT}% of limit)"
echo "  Size limit: ${SIZE_LIMIT_MB}MB"
echo "  Remaining budget: ${REMAINING_MB}MB"
echo ""

# Check if size is within limit
if (( $(echo "$SIZE_MB > $SIZE_LIMIT_MB" | bc -l) )); then
    EXCESS=$(echo "scale=2; $SIZE_MB - $SIZE_LIMIT_MB" | bc)
    echo "❌ FAIL: Image size ${SIZE_MB}MB exceeds limit of ${SIZE_LIMIT_MB}MB by ${EXCESS}MB"
    echo ""
    echo "Suggested actions:"
    echo "  - Check for documentation: docker run --rm $IMAGE_NAME ls -la /usr/share/doc"
    echo "  - Check for man pages: docker run --rm $IMAGE_NAME ls -la /usr/share/man"
    echo "  - Check for locales: docker run --rm $IMAGE_NAME ls -la /usr/share/locale"
    echo "  - Analyze layers: docker history --human=true $IMAGE_NAME"
    exit 1
fi

echo "✓ PASS: Image size ${SIZE_MB}MB is within limit of ${SIZE_LIMIT_MB}MB"
echo ""

# Test 2: Filesystem Validation
echo "=== Filesystem Validation ==="

# Test for non-essential files
echo "Checking for non-essential files..."

FAILURES=0

# Check documentation
if docker run --rm $IMAGE_NAME test -d /usr/share/doc; then
    DOCS_SIZE=$(docker run --rm $IMAGE_NAME du -sh /usr/share/doc 2>/dev/null | cut -f1 || echo "unknown")
    echo "  ❌ FAIL: Documentation directory exists at /usr/share/doc (${DOCS_SIZE})"
    FAILURES=$((FAILURES + 1))
else
    echo "  ✓ PASS: No documentation directory"
fi

# Check man pages
if docker run --rm $IMAGE_NAME test -d /usr/share/man; then
    MAN_SIZE=$(docker run --rm $IMAGE_NAME du -sh /usr/share/man 2>/dev/null | cut -f1 || echo "unknown")
    echo "  ❌ FAIL: Man pages directory exists at /usr/share/man (${MAN_SIZE})"
    FAILURES=$((FAILURES + 1))
else
    echo "  ✓ PASS: No man pages directory"
fi

# Check locales
if docker run --rm $IMAGE_NAME test -d /usr/share/locale; then
    LOCALE_SIZE=$(docker run --rm $IMAGE_NAME du -sh /usr/share/locale 2>/dev/null | cut -f1 || echo "unknown")
    echo "  ❌ FAIL: Locale directory exists at /usr/share/locale (${LOCALE_SIZE})"
    FAILURES=$((FAILURES + 1))
else
    echo "  ✓ PASS: No locale directory"
fi

# Check package manager cache
if docker run --rm $IMAGE_NAME test -d /var/cache/apk && [ "$(docker run --rm $IMAGE_NAME ls /var/cache/apk | wc -l)" -gt 0 ]; then
    echo "  ❌ FAIL: Package manager cache not cleaned"
    FAILURES=$((FAILURES + 1))
else
    echo "  ✓ PASS: Package manager cache cleaned"
fi

# Check for build tools
if docker run --rm $IMAGE_NAME which gcc >/dev/null 2>&1; then
    echo "  ❌ FAIL: Build tool (gcc) found in runtime image"
    FAILURES=$((FAILURES + 1))
else
    echo "  ✓ PASS: No build tools"
fi

echo ""

if [ $FAILURES -gt 0 ]; then
    echo "❌ FAIL: Filesystem validation failed with $FAILURES errors"
    exit 1
fi

echo "✓ PASS: All filesystem checks passed"
echo ""

# Test 3: Layer Analysis (optional)
echo "=== Layer Analysis (optional) ==="
echo "Top 5 largest layers:"
docker history --human=true --no-trunc $IMAGE_NAME | head -n 6 | tail -n 5 | awk '{printf "  Layer %d: %s\n", NR-1, $2}'
echo ""

# Summary
echo "=== Test Summary ==="
echo "✓ Image size compliance: PASSED (${SIZE_MB}MB ≤ ${SIZE_LIMIT_MB}MB)"
echo "✓ Filesystem validation: PASSED (no non-essential files)"
echo ""
echo "Image is ready for deployment!"
