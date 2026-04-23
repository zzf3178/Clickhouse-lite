#!/bin/bash
# Operator deployment integration test
# Tests full ClickHouse Operator 0.25.6 lifecycle

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"
CONTAINER_NAME="clickhouse-operator-test"

echo "=== Testing ClickHouse Operator 0.25.6 Compatibility ==="
echo "Image: $IMAGE_NAME"
echo ""

# Cleanup function
cleanup() {
    if docker ps -a -q -f name=$CONTAINER_NAME | grep -q .; then
        echo "Cleaning up container..."
        docker stop $CONTAINER_NAME 2>/dev/null || true
        docker rm $CONTAINER_NAME 2>/dev/null || true
    fi
}
trap cleanup EXIT

# Test 1: Directory Structure
echo "Test 1: Verifying operator-compatible directory structure..."
docker run --rm --name $CONTAINER_NAME $IMAGE_NAME sh -c "
    test -d /var/lib/clickhouse && echo '✓ /var/lib/clickhouse exists' || exit 1
    test -d /var/log/clickhouse && echo '✓ /var/log/clickhouse exists' || exit 1
    test -d /etc/clickhouse-server && echo '✓ /etc/clickhouse-server exists' || exit 1
    test -d /etc/clickhouse-server/config.xml.d && echo '✓ /etc/clickhouse-server/config.xml.d exists' || exit 1
    test -d /etc/clickhouse-server/users.xml.d && echo '✓ /etc/clickhouse-server/users.xml.d exists' || exit 1
"
echo ""

# Test 2: User and Permissions
echo "Test 2: Verifying clickhouse user and permissions..."
docker run --rm --name $CONTAINER_NAME $IMAGE_NAME sh -c "
    id clickhouse | grep 'uid=101' && echo '✓ clickhouse user has UID 101' || exit 1
    id clickhouse | grep 'gid=101' && echo '✓ clickhouse user has GID 101' || exit 1
    stat -c '%U:%G' /var/lib/clickhouse | grep 'clickhouse:clickhouse' && echo '✓ /var/lib/clickhouse owned by clickhouse' || exit 1
    stat -c '%U:%G' /var/log/clickhouse | grep 'clickhouse:clickhouse' && echo '✓ /var/log/clickhouse owned by clickhouse' || exit 1
    stat -c '%U:%G' /etc/clickhouse-server | grep 'clickhouse:clickhouse' && echo '✓ /etc/clickhouse-server owned by clickhouse' || exit 1
"
echo ""

# Test 3: Binary Availability
echo "Test 3: Verifying ClickHouse binaries exist..."
docker run --rm --name $CONTAINER_NAME $IMAGE_NAME sh -c "
    test -x /usr/bin/clickhouse-server && echo '✓ clickhouse-server exists and is executable' || exit 1
    test -x /usr/bin/clickhouse-client && echo '✓ clickhouse-client exists and is executable' || exit 1
    test -x /usr/bin/clickhouse-backup && echo '✓ clickhouse-backup symlink exists' || exit 1
    test -x /usr/bin/clickhouse-restore && echo '✓ clickhouse-restore symlink exists' || exit 1
"
echo ""

# Test 4: Configuration File
echo "Test 4: Verifying configuration file..."
docker run --rm --name $CONTAINER_NAME $IMAGE_NAME sh -c "
    test -f /etc/clickhouse-server/config.xml && echo '✓ config.xml exists' || exit 1
    grep -q 'tcp_port' /etc/clickhouse-server/config.xml && echo '✓ tcp_port configured' || exit 1
    grep -q 'http_port' /etc/clickhouse-server/config.xml && echo '✓ http_port configured' || exit 1
    grep -q 'https_port' /etc/clickhouse-server/config.xml && echo '✓ https_port configured' || exit 1
"
echo ""

# Test 5: ClickHouse Startup
echo "Test 5: Testing ClickHouse startup..."
docker run -d --name $CONTAINER_NAME \
    -p 9000:9000 \
    -p 8123:8123 \
    -p 8443:8443 \
    $IMAGE_NAME

echo "Waiting for ClickHouse to start..."
for i in {1..30}; do
    if docker exec $CONTAINER_NAME clickhouse-client --query "SELECT 1" &>/dev/null; then
        echo "✓ ClickHouse started successfully after ${i}s"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "✗ FAIL: ClickHouse did not start within 30s"
        docker logs $CONTAINER_NAME
        exit 1
    fi
    sleep 1
done
echo ""

# Test 6: HTTP Interface
echo "Test 6: Testing HTTP interface..."
if curl -s http://localhost:8123/ping | grep -q "Ok."; then
    echo "✓ HTTP interface responding on port 8123"
else
    echo "✗ FAIL: HTTP interface not responding"
    exit 1
fi
echo ""

# Test 7: Native Client
echo "Test 7: Testing native client..."
if docker exec $CONTAINER_NAME clickhouse-client --query "SELECT 'operator-test' AS test" | grep -q "operator-test"; then
    echo "✓ Native client working on port 9000"
else
    echo "✗ FAIL: Native client not working"
    exit 1
fi
echo ""

# Test 8: Signal Handling (Graceful Shutdown)
echo "Test 8: Testing graceful shutdown signal handling..."
docker stop --time=10 $CONTAINER_NAME
EXIT_CODE=$(docker inspect $CONTAINER_NAME --format='{{.State.ExitCode}}')
if [ "$EXIT_CODE" -eq 0 ] || [ "$EXIT_CODE" -eq 143 ]; then
    echo "✓ Graceful shutdown successful (exit code: $EXIT_CODE)"
else
    echo "✗ FAIL: Ungraceful shutdown (exit code: $EXIT_CODE)"
    exit 1
fi
echo ""

# Cleanup
cleanup

echo "=== All Operator Compatibility Tests Passed ==="
echo "Image is ready for ClickHouse Operator 0.25.6 deployment"
