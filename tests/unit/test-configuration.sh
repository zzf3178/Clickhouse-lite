#!/bin/bash
# Configuration mounting validation test
# Tests ConfigMap/Secret mounting and application

set -e

IMAGE_NAME="${1:-clickhouse-minimal:25.8.18}"

echo "=========================================="
echo "Configuration Mounting Validation Tests"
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
    docker rm -f config-test-server config-test-mount 2>/dev/null || true
}
trap cleanup EXIT

# Test 1: Verify configuration directories exist
echo ""
echo "Test 1: Configuration directories exist in image"
container_id=$(docker create --rm "$IMAGE_NAME")
result=$(docker exec "$container_id" ls -la /etc/clickhouse-server/config.xml.d 2>/dev/null && echo "EXISTS" || echo "MISSING")
docker rm -f "$container_id" >/dev/null 2>&1 || true

if [ "$result" = "EXISTS" ]; then
    report_test "config.xml.d directory exists" "PASS" "Directory /etc/clickhouse-server/config.xml.d found"
else
    report_test "config.xml.d directory exists" "FAIL" "Directory /etc/clickhouse-server/config.xml.d not found"
fi

# Test 2: Verify users.xml.d directory exists
echo ""
echo "Test 2: Users configuration directory exists"
container_id=$(docker create --rm "$IMAGE_NAME")
result=$(docker exec "$container_id" ls -la /etc/clickhouse-server/users.xml.d 2>/dev/null && echo "EXISTS" || echo "MISSING")
docker rm -f "$container_id" >/dev/null 2>&1 || true

if [ "$result" = "EXISTS" ]; then
    report_test "users.xml.d directory exists" "PASS" "Directory /etc/clickhouse-server/users.xml.d found"
else
    report_test "users.xml.d directory exists" "FAIL" "Directory /etc/clickhouse-server/users.xml.d not found"
fi

# Test 3: Test custom config.xml mounting
echo ""
echo "Test 3: Custom config.xml mounting"
cat > /tmp/test-config.xml <<'EOF'
<clickhouse>
    <test_setting>
        <custom_value>true</custom_value>
    </test_setting>
</clickhouse>
EOF

docker run -d --name config-test-mount \
    -v /tmp/test-config.xml:/etc/clickhouse-server/config.xml.d/custom.xml \
    "$IMAGE_NAME"

# Wait for container to start
sleep 10

if docker ps | grep -q config-test-mount; then
    # Check if custom config is present
    if docker exec config-test-mount cat /etc/clickhouse-server/config.xml.d/custom.xml | grep -q "custom_value"; then
        report_test "Custom config.xml mounting" "PASS" "Custom configuration file mounted successfully"
    else
        report_test "Custom config.xml mounting" "FAIL" "Custom configuration file not accessible"
    fi
else
    report_test "Custom config.xml mounting" "FAIL" "Container failed to start with custom config"
fi

docker rm -f config-test-mount >/dev/null 2>&1 || true

# Test 4: Test custom users.xml mounting
echo ""
echo "Test 4: Custom users.xml mounting"
cat > /tmp/test-users.xml <<'EOF'
<clickhouse>
    <users>
        <profiles>
            <default>
                <max_memory_usage>20000000000</max_memory_usage>
            </default>
        </profiles>
    </users>
</clickhouse>
EOF

docker run -d --name config-test-mount \
    -v /tmp/test-users.xml:/etc/clickhouse-server/users.xml.d/custom-users.xml \
    "$IMAGE_NAME"

sleep 10

if docker ps | grep -q config-test-mount; then
    if docker exec config-test-mount cat /etc/clickhouse-server/users.xml.d/custom-users.xml | grep -q "max_memory_usage"; then
        report_test "Custom users.xml mounting" "PASS" "Custom users configuration mounted successfully"
    else
        report_test "Custom users.xml mounting" "FAIL" "Custom users configuration not accessible"
    fi
else
    report_test "Custom users.xml mounting" "FAIL" "Container failed to start with custom users config"
fi

docker rm -f config-test-mount >/dev/null 2>&1 || true

# Test 5: Test XML validation in entrypoint
echo ""
echo "Test 5: XML validation for invalid config"
cat > /tmp/invalid-config.xml <<'EOF'
<clickhouse>
    <invalid_xml>
        <missing_closing_tag
    </invalid_xml>
EOF

docker run -d --name config-test-mount \
    -v /tmp/invalid-config.xml:/etc/clickhouse-server/config.xml.d/invalid.xml \
    "$IMAGE_NAME" 2>&1

sleep 10

# Container should exit due to invalid XML
if docker ps | grep -q config-test-mount; then
    report_test "XML validation rejects invalid config" "FAIL" "Container started with invalid XML (should have failed)"
else
    report_test "XML validation rejects invalid config" "PASS" "Container correctly rejected invalid XML"
fi

docker rm -f config-test-mount >/dev/null 2>&1 || true

# Test 6: Test SIGHUP configuration reload
echo ""
echo "Test 6: Configuration hot-reload via SIGHUP"
docker run -d --name config-test-server "$IMAGE_NAME"
sleep 10

# Get ClickHouse PID
pid=$(docker exec config-test-server cat /proc/$(docker exec config-test-server pidof clickhouse-server)/status | grep PPid | awk '{print $2}')

if [ -n "$pid" ]; then
    # Send SIGHUP
    docker exec config-test-server kill -HUP $(docker exec config-test-server pidof clickhouse-server)
    sleep 2

    # Check if process is still running
    if docker ps | grep -q config-test-server; then
        report_test "SIGHUP configuration reload" "PASS" "ClickHouse accepted SIGHUP and stayed running"
    else
        report_test "SIGHUP configuration reload" "FAIL" "ClickHouse crashed after SIGHUP"
    fi
else
    report_test "SIGHUP configuration reload" "FAIL" "Could not find ClickHouse process"
fi

docker rm -f config-test-server >/dev/null 2>&1 || true

# Test 7: Verify default minimal.xml is valid
echo ""
echo "Test 7: Default minimal.xml is valid XML"
cat > /tmp/test-default-config.sh <<'EOF'
#!/bin/sh
set -e
if xmllint --noout /etc/clickhouse-server/config.xml 2>/dev/null; then
    echo "VALID"
else
    echo "INVALID"
fi
EOF
chmod +x /tmp/test-default-config.sh

result=$(docker run --rm "$IMAGE_NAME" /bin/sh /tmp/test-default-config.sh)
rm -f /tmp/test-default-config.sh

if [ "$result" = "VALID" ]; then
    report_test "Default minimal.xml is valid" "PASS" "Configuration file has valid XML syntax"
else
    report_test "Default minimal.xml is valid" "FAIL" "Configuration file has invalid XML syntax"
fi

# Test 8: Verify operator can mount multiple config fragments
echo ""
echo "Test 8: Multiple config fragments mounting"
mkdir -p /tmp/config-fragments
cat > /tmp/config-fragments/fragment1.xml <<'EOF'
<clickhouse>
    <fragment1>true</fragment1>
</clickhouse>
EOF
cat > /tmp/config-fragments/fragment2.xml <<'EOF'
<clickhouse>
    <fragment2>true</fragment2>
</clickhouse>
EOF

docker run -d --name config-test-mount \
    -v /tmp/config-fragments:/etc/clickhouse-server/config.xml.d \
    "$IMAGE_NAME"

sleep 10

if docker ps | grep -q config-test-mount; then
    frag1_count=$(docker exec config-test-mount ls -1 /etc/clickhouse-server/config.xml.d/*.xml 2>/dev/null | wc -l)
    if [ "$frag1_count" -ge 2 ]; then
        report_test "Multiple config fragments mounting" "PASS" "Both config fragments mounted successfully"
    else
        report_test "Multiple config fragments mounting" "FAIL" "Expected at least 2 config fragments, found $frag1_count"
    fi
else
    report_test "Multiple config fragments mounting" "FAIL" "Container failed to start with multiple config fragments"
fi

docker rm -f config-test-mount >/dev/null 2>&1 || true
rm -rf /tmp/config-fragments

# Summary
echo ""
echo "=========================================="
echo "Test Summary"
echo "=========================================="
echo "Passed: $TESTS_PASSED"
echo "Failed: $TESTS_FAILED"
echo ""

if [ $TESTS_FAILED -eq 0 ]; then
    echo "✓ All configuration tests passed!"
    exit 0
else
    echo "✗ Some configuration tests failed"
    exit 1
fi
