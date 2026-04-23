# Unit Tests

Unit tests for minimal ClickHouse image build components.

These tests validate:
- Library dependency verification (ldd checks)
- Configuration file validation

Test files:
- test-dependencies.sh - Library dependency verification
- test-configuration.sh - Config mounting validation

Run all unit tests:
```bash
for test in test-*.sh; do
    echo "Running $test..."
    ./"$test"
done
```
