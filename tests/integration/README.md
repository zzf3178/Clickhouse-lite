# Integration Tests

Integration tests for minimal ClickHouse image.

These tests validate:
- Operator compatibility (deployment, scaling, backup, restore)
- Image size compliance (≤250MB requirement)
- Performance benchmarks (within 5% of official image)
- Security vulnerability scanning

Test files:
- test-operator-deployment.sh - Operator integration test
- test-size-compliance.sh - Image size verification
- test-performance.sh - Benchmark vs official image
- test-security.sh - Security scanning

Run all tests:
```bash
for test in test-*.sh; do
    echo "Running $test..."
    ./"$test"
done
```
