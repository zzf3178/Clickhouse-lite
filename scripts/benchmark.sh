#!/bin/bash
# Performance benchmarking script
# Runs comprehensive performance tests on ClickHouse image

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"
CONTAINER_NAME="clickhouse-benchmark"
NUM_ROWS=10000000  # 10M rows for realistic test

echo "=== ClickHouse Performance Benchmark ==="
echo "Image: $IMAGE_NAME"
echo "Test data: $NUM_ROWS rows"
echo ""

# Cleanup function
cleanup() {
    if docker ps -a -q -f name=$CONTAINER_NAME | grep -q .; then
        echo "Cleaning up benchmark container..."
        docker stop $CONTAINER_NAME 2>/dev/null || true
        docker rm $CONTAINER_NAME 2>/dev/null || true
    fi
}
trap cleanup EXIT

# Start container
echo "Starting container..."
docker run -d --name $CONTAINER_NAME \
    -p 9000:9000 \
    -p 8123:8123 \
    $IMAGE_NAME

echo "Waiting for ClickHouse to start..."
for i in {1..30}; do
    if docker exec $CONTAINER_NAME clickhouse-client --query "SELECT 1" &>/dev/null; then
        echo "✓ ClickHouse started after ${i}s"
        break
    fi
    if [ $i -eq 30 ]; then
        echo "✗ FAIL: ClickHouse did not start within 30s"
        exit 1
    fi
    sleep 1
done
echo ""

# Benchmark 1: CREATE TABLE
echo "Benchmark 1: CREATE TABLE (MergeTree engine)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    CREATE TABLE benchmark.merge_tree_test (
        id UInt64,
        timestamp DateTime,
        level String,
        message String,
        service String,
        hostname String
    ) ENGINE = MergeTree()
    ORDER BY (id, timestamp)
    SETTINGS index_granularity = 8192
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 2: INSERT performance
echo "Benchmark 2: INSERT performance ($NUM_ROWS rows)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    INSERT INTO benchmark.merge_tree_test
    SELECT
        number AS id,
        toDateTime(number * 60) AS timestamp,
        toString(number % 8) AS level,
        'Benchmark log message ' || toString(number) AS message,
        'service-' || toString(number % 10) AS service,
        'host-' || toString(number % 5) AS hostname
    FROM numbers($NUM_ROWS)
    FORMAT TabSeparated
"
END_TIME=$(date +%s%N)
DURATION_SEC=$(echo "scale=2; ($END_TIME - START_TIME) / 1000000000" | bc)
THROUGHPUT=$(echo "scale=0; $NUM_ROWS / $DURATION_SEC" | bc)
echo "  Duration: ${DURATION_SEC}s"
echo "  Throughput: ${THROUGHPUT} rows/s"
echo ""

# Benchmark 3: Point SELECT
echo "Benchmark 3: Point SELECT (single row)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    SELECT * FROM benchmark.merge_tree_test WHERE id = $((NUM_ROWS / 2))
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 4: Range SELECT
echo "Benchmark 4: Range SELECT ($((NUM_ROWS / 10)) rows)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    SELECT count() FROM benchmark.merge_tree_test
    WHERE id >= $((NUM_ROWS / 2))
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 5: Aggregation query
echo "Benchmark 5: Aggregation query (GROUP BY)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    SELECT
        level,
        count() AS cnt,
        avg(id) AS avg_id
    FROM benchmark.merge_tree_test
    GROUP BY level
    ORDER BY cnt DESC
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 6: Full table scan
echo "Benchmark 6: Full table scan (count all rows)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    SELECT count() FROM benchmark.merge_tree_test
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 7: Complex query with multiple operations
echo "Benchmark 7: Complex query (filter + aggregation + sort)"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    SELECT
        service,
        hostname,
        count() AS cnt,
        min(timestamp) AS first_seen,
        max(timestamp) AS last_seen
    FROM benchmark.merge_tree_test
    WHERE level = 'INFO'
    GROUP BY service, hostname
    ORDER BY cnt DESC
    LIMIT 10
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Benchmark 8: DROP TABLE
echo "Benchmark 8: DROP TABLE"
START_TIME=$(date +%s%N)
docker exec $CONTAINER_NAME clickhouse-client --query "
    DROP TABLE benchmark.merge_tree_test
"
END_TIME=$(date +%s%N)
DURATION_MS=$(( (END_TIME - START_TIME) / 1000000 ))
echo "  Time: ${DURATION_MS}ms"
echo ""

# Summary
echo "=== Benchmark Summary ==="
echo "All benchmarks completed successfully on $IMAGE_NAME"
echo ""
echo "Note: For accurate performance comparison, run this script on both"
echo "      the minimal image and the official image with identical hardware."
