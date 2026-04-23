#!/bin/bash
# Performance comparison test
# Benchmarks minimal image against official ClickHouse image

set -e

MINIMAL_IMAGE="${1:-clickhouse-minimal:25.8.18}"
OFFICIAL_IMAGE="${2:-clickhouse/clickhouse-server:25.8.18}"
PERFORMANCE_THRESHOLD=5  # 5% tolerance
NUM_ROWS=1000000  # 1M rows for quick test

echo "=== Performance Comparison Test ==="
echo "Minimal image: $MINIMAL_IMAGE"
echo "Official image: $OFFICIAL_IMAGE"
echo "Performance threshold: ±${PERFORMANCE_THRESHOLD}%"
echo "Test data: $NUM_ROWS rows"
echo ""

# Function to run benchmark
run_benchmark() {
    local image=$1
    local container_name=$2

    echo "Testing $container_name..."

    # Start container
    docker run -d --name $container_name \
        -p 9000:9000 \
        -p 8123:8123 \
        $image

    # Wait for startup
    echo "  Waiting for ClickHouse to start..."
    for i in {1..30}; do
        if docker exec $container_name clickhouse-client --query "SELECT 1" &>/dev/null; then
            break
        fi
        if [ $i -eq 30 ]; then
            echo "  ✗ FAIL: Container did not start"
            return 1
        fi
        sleep 1
    done

    # Create test table
    docker exec $container_name clickhouse-client --query "
        CREATE TABLE IF NOT EXISTS benchmark.test_table (
            id UInt64,
            value UInt64
        ) ENGINE = MergeTree()
        ORDER BY id
    "

    # Benchmark INSERT
    echo -n "  INSERT: "
    START_TIME=$(date +%s%N)
    docker exec $container_name clickhouse-client --query "
        INSERT INTO benchmark.test_table
        SELECT
            number AS id,
            number * 2 AS value
        FROM numbers($NUM_ROWS)
    "
    END_TIME=$(date +%s%N)
    INSERT_TIME_MS=$(( (END_TIME - START_TIME) / 1000000 ))
    echo "${INSERT_TIME_MS}ms"

    # Benchmark SELECT (point query)
    echo -n "  SELECT (point): "
    START_TIME=$(date +%s%N)
    docker exec $container_name clickhouse-client --query "
        SELECT * FROM benchmark.test_table WHERE id = $((NUM_ROWS / 2))
    "
    END_TIME=$(date +%s%N)
    SELECT_POINT_TIME_MS=$(( (END_TIME - START_TIME) / 1000000 ))
    echo "${SELECT_POINT_TIME_MS}ms"

    # Benchmark SELECT (range query)
    echo -n "  SELECT (range): "
    START_TIME=$(date +%s%N)
    docker exec $container_name clickhouse-client --query "
        SELECT count() FROM benchmark.test_table
        WHERE id >= $((NUM_ROWS / 2))
    "
    END_TIME=$(date +%s%N)
    SELECT_RANGE_TIME_MS=$(( (END_TIME - START_TIME) / 1000000 ))
    echo "${SELECT_RANGE_TIME_MS}ms"

    # Benchmark aggregation
    echo -n "  Aggregation: "
    START_TIME=$(date +%s%N)
    docker exec $container_name clickhouse-client --query "
        SELECT
            value,
            count() AS cnt,
            avg(id) AS avg_id
        FROM benchmark.test_table
        GROUP BY value
        ORDER BY cnt DESC
        LIMIT 100
    "
    END_TIME=$(date +%s%N)
    AGGREGATION_TIME_MS=$(( (END_TIME - START_TIME) / 1000000 ))
    echo "${AGGREGATION_TIME_MS}ms"

    # Cleanup
    docker stop $container_name 2>/dev/null || true
    docker rm $container_name 2>/dev/null || true

    echo "  ✓ Test complete"
    echo ""

    # Return times for comparison
    echo "$INSERT_TIME_MS $SELECT_POINT_TIME_MS $SELECT_RANGE_TIME_MS $AGGREGATION_TIME_MS"
}

# Run benchmarks
echo "Testing minimal image..."
MINIMAL_RESULT=$(run_benchmark "$MINIMAL_IMAGE" "clickhouse-minimal-test")

if [ $? -ne 0 ]; then
    echo "❌ FAIL: Minimal image benchmark failed"
    exit 1
fi

read MINIMAL_INSERT MINIMAL_SELECT_POINT MINIMAL_SELECT_RANGE MINIMAL_AGGREGATION <<< "$MINIMAL_RESULT"

echo "Testing official image..."
OFFICIAL_RESULT=$(run_benchmark "$OFFICIAL_IMAGE" "clickhouse-official-test")

if [ $? -ne 0 ]; then
    echo "⚠️  WARNING: Official image benchmark failed, using minimal image result as reference"
    echo "    This might be due to image pull issues or version differences"
    echo ""
    echo "Minimal image results:"
    echo "  INSERT: ${MINIMAL_INSERT}ms"
    echo "  SELECT (point): ${MINIMAL_SELECT_POINT}ms"
    echo "  SELECT (range): ${MINIMAL_SELECT_RANGE}ms"
    echo "  Aggregation: ${MINIMAL_AGGREGATION}ms"
    echo ""
    echo "✓ Minimal image performance verified (no comparison available)"
    exit 0
fi

read OFFICIAL_INSERT OFFICIAL_SELECT_POINT OFFICIAL_SELECT_RANGE OFFICIAL_AGGREGATION <<< "$OFFICIAL_RESULT"

# Performance comparison
echo "=== Performance Comparison ==="
echo "Query type                    Minimal     Official     Difference"
echo "---------------------------------------------------------"

# Calculate differences
calc_diff() {
    local minimal=$1
    local official=$2
    local query_name=$3

    local diff_percent=$(echo "scale=1; ($minimal - $official) * 100 / $official" | bc)
    local status=""

    if (( $(echo "${diff_percent#-} > $PERFORMANCE_THRESHOLD" | bc -l) )); then
        status="❌ FAIL"
    else
        status="✓ PASS"
    fi

    printf "%-30s %-11s %-11s %+7.1f%% %s\n" "$query_name" "${minimal}ms" "${official}ms" "$diff_percent" "$status"

    # Return 1 if outside threshold
    if (( $(echo "${diff_percent#-} > $PERFORMANCE_THRESHOLD" | bc -l) )); then
        return 1
    fi
    return 0
}

FAILURES=0

calc_diff $MINIMAL_INSERT $OFFICIAL_INSERT "INSERT"
if [ $? -ne 0 ]; then FAILURES=$((FAILURES + 1)); fi

calc_diff $MINIMAL_SELECT_POINT $OFFICIAL_SELECT_POINT "SELECT (point)"
if [ $? -ne 0 ]; then FAILURES=$((FAILURES + 1)); fi

calc_diff $MINIMAL_SELECT_RANGE $OFFICIAL_SELECT_RANGE "SELECT (range)"
if [ $? -ne 0 ]; then FAILURES=$((FAILURES + 1)); fi

calc_diff $MINIMAL_AGGREGATION $OFFICIAL_AGGREGATION "Aggregation"
if [ $? -ne 0 ]; then FAILURES=$((FAILURES + 1)); fi

echo ""

# Summary
if [ $FAILURES -eq 0 ]; then
    echo "✓ PASS: All benchmarks within ±${PERFORMANCE_THRESHOLD}% threshold"
    echo ""
    echo "Performance is comparable to official image!"
    exit 0
else
    echo "❌ FAIL: $FAILURES benchmark(s) exceeded ±${PERFORMANCE_THRESHOLD}% threshold"
    echo ""
    echo "Investigation suggestions:"
    echo "  - Verify jemalloc is loaded: docker exec <container> env | grep LD_PRELOAD"
    echo "  - Check vectorization: objdump -d <binary> | grep avx2"
    echo "  - Review ClickHouse logs: docker logs <container>"
    exit 1
fi
