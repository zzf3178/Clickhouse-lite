#!/bin/bash
# Port exposure and connectivity tests
# Tests TCP 9000, HTTP 8123, and monitoring 8443 ports

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"

echo "=========================================="
echo "Port Exposure and Connectivity Tests"
echo "Image: $IMAGE_NAME"
echo "=========================================="

# Test counter
TESTS_PASSED=0
TESTS_FAILED=0

# Function to report test result
report_test() {
    local test_name="$1"
    local result="$2"
    local details="$3"

    if [ "$result" = "PASS" ]; then
        echo "✓ PASS: $test_name"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo "✗ FAIL: $test_name"
        echo "  Details: $details"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

# Cleanup function
cleanup() {
    echo "Cleaning up test containers..."
    docker rm -f port-test-server 2>/dev/null || true
}
trap cleanup EXIT

# Test 1: Verify ports are exposed in image
echo ""
echo "Test 1: Verify ports are exposed in Docker image"
exposed_ports=$(docker inspect --format='{{range $p, $conf := .Config.ExposedPorts}}{{.}} {{end}}' "$IMAGE_NAME" 2>/dev/null | tr -d '/tcp' | tr -d '/udp' || echo "")

port_9000_found=0
port_8123_found=0
port_8443_found=0

for port in $exposed_ports; do
    case $port in
        9000) port_9000_found=1 ;;
        8123) port_8123_found=1 ;;
        8443) port_8443_found=1 ;;
    esac
done

if [ $port_9000_found -eq 1 ] && [ $port_8123_found -eq 1 ] && [ $port_8443_found -eq 1 ]; then
    report_test "All ports exposed" "PASS" "Ports 9000, 8123, 8443 are exposed"
else
    report_test "All ports exposed" "FAIL" "Missing exposed ports: 9000=$port_9000_found 8123=$port_8123_found 8443=$port_8443_found"
fi

# Test 2: Verify port configuration in minimal.xml
echo ""
echo "Test 2: Verify port configuration in minimal.xml"
container_id=$(docker create --rm "$IMAGE_NAME")
tcp_port=$(docker exec "$container_id" grep -o '<tcp_port>[^<]*' /etc/clickhouse-server/config.xml | grep -o '[0-9]*')
http_port=$(docker exec "$container_id" grep -o '<http_port>[^<]*' /etc/clickhouse-server/config.xml | grep -o '[0-9]*')
https_port=$(docker exec "$container_id" grep -o '<https_port>[^<]*' /etc/clickhouse-server/config.xml | grep -o '[0-9]*')
docker rm -f "$container_id" >/dev/null 2>&1 || true

if [ "$tcp_port" = "9000" ] && [ "$http_port" = "8123" ] && [ "$https_port" = "8443" ]; then
    report_test "Port configuration in minimal.xml" "PASS" "TCP=$tcp_port, HTTP=$http_port, HTTPS=$https_port"
else
    report_test "Port configuration in minimal.xml" "FAIL" "Expected 9000/8123/8443, got TCP=$tcp_port HTTP=$http_port HTTPS=$https_port"
fi

# Test 3: Test TCP port 9000 connectivity with native client
echo ""
echo "Test 3: TCP port 9000 connectivity (native protocol)"
docker run -d --name port-test-server \
    -p 9000:9000 \
    -p 8123:8123 \
    -p 8443:8443 \
    "$IMAGE_NAME"

# Wait for ClickHouse to start
echo "Waiting for ClickHouse to start..."
sleep 15

# Test native protocol connection
if docker exec port-test-server clickhouse-client --query "SELECT 1" 2>/dev/null | grep -q "1"; then
    report_test "TCP port 9000 connectivity" "PASS" "Native client successfully connected on port 9000"
else
    report_test "TCP port 9000 connectivity" "FAIL" "Native client failed to connect on port 9000"
fi

# Test 4: Test HTTP port 8123 connectivity
echo ""
echo "Test 4: HTTP port 8123 connectivity (HTTP interface)"
http_response=$(curl -s http://localhost:8123/ping 2>/dev/null || echo "")

if [ "$http_response" = "Ok." ]; then
    report_test "HTTP port 8123 connectivity" "PASS" "HTTP endpoint returned 'Ok.'"
else
    report_test "HTTP port 8123 connectivity" "FAIL" "HTTP endpoint did not return expected response: $http_response"
fi

# Test 5: Test HTTP query interface on port 8123
echo ""
echo "Test 5: HTTP query interface on port 8123"
query_result=$(curl -s "http://localhost:8123/?query=SELECT%201" 2>/dev/null || echo "")

if [ "$query_result" = "1" ]; then
    report_test "HTTP query interface" "PASS" "HTTP query executed successfully"
else
    report_test "HTTP query interface" "FAIL" "HTTP query failed, result: $query_result"
fi

# Test 6: Test monitoring port 8443 metrics endpoint
echo ""
echo "Test 6: Monitoring port 8443 metrics endpoint"
metrics_response=$(curl -sk https://localhost:8443/metrics 2>/dev/null || echo "")

if [ -n "$metrics_response" ] && echo "$metrics_response" | grep -q "clickhouse"; then
    report_test "Monitoring port 8443 metrics" "PASS" "Metrics endpoint accessible and contains ClickHouse metrics"
else
    report_test "Monitoring port 8443 metrics" "FAIL" "Metrics endpoint not accessible or missing data"
fi

# Test 7: Test HTTPS port 8443 ping endpoint
echo ""
echo "Test 7: HTTPS port 8443 ping endpoint"
ping_response=$(curl -sk https://localhost:8443/ping 2>/dev/null || echo "")

if [ "$ping_response" = "Ok." ]; then
    report_test "HTTPS port 8443 ping" "PASS" "HTTPS ping endpoint returned 'Ok.'"
else
    report_test "HTTPS port 8443 ping" "FAIL" "HTTPS ping endpoint failed, response: $ping_response"
fi

# Test 8: Verify ClickHouse is listening on all ports
echo ""
echo "Test 8: Verify ClickHouse is listening on all ports"
listening_info=$(docker exec port-test-server netstat -tln 2>/dev/null || docker exec port-test-server ss -tln 2>/dev/null || echo "")

port_9000_listening=0
port_8123_listening=0
port_8443_listening=0

if echo "$listening_info" | grep -q ":9000"; then
    port_9000_listening=1
fi
if echo "$listening_info" | grep -q ":8123"; then
    port_8123_listening=1
fi
if echo "$listening_info" | grep -q ":8443"; then
    port_8443_listening=1
fi

if [ $port_9000_listening -eq 1 ] && [ $port_8123_listening -eq 1 ] && [ $port_8443_listening -eq 1 ]; then
    report_test "All ports listening" "PASS" "ClickHouse is listening on ports 9000, 8123, 8443"
else
    report_test "All ports listening" "FAIL" "Not all ports listening: 9000=$port_9000_listening 8123=$port_8123_listening 8443=$port_8443_listening"
fi

# Test 9: Verify standard monitoring tools can collect metrics
echo ""
echo "Test 9: Verify monitoring tools can collect metrics (Prometheus format)"

# Check if metrics are in Prometheus format
if echo "$metrics_response" | grep -qE "^clickhouse_[a-zA-Z_]+.*\s+\d+$"; then
    report_test "Prometheus format metrics" "PASS" "Metrics are in Prometheus-compatible format"
else
    report_test "Prometheus format metrics" "FAIL" "Metrics are not in Prometheus format"
fi

# Test 10: Test remote client connection via port mapping
echo ""
echo "Test 10: Remote client connection test"
# Create a temporary container to test remote connection
docker run --rm --link port-test-server:clickhouse "$IMAGE_NAME" \
    clickhouse-client --host clickhouse --port 9000 --query "SELECT 1" 2>/dev/null | grep -q "1"

if [ $? -eq 0 ]; then
    report_test "Remote client connection" "PASS" "Remote client connected successfully via link"
else
    report_test "Remote client connection" "FAIL" "Remote client failed to connect"
fi

# Summary
echo ""
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo "Passed: $TESTS_PASSED"
echo "Failed: $TESTS_FAILED"
echo ""

if [ $TESTS_FAILED -eq 0 ]; then
    echo "✓ All port exposure tests passed!"
    exit 0
else
    echo "✗ Some port exposure tests failed"
    exit 1
fi
