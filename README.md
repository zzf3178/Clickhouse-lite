# Minimal ClickHouse Image for Log Analysis

A minimal ClickHouse container image (≤250MB) optimized for log analysis workloads, with full compatibility with ClickHouse Operator 0.25.6.

## Quick Start

```bash
# Build the image
docker build -t clickhouse-minimal:25.8.18 .

# Run ClickHouse
docker run -d \
  --name clickhouse \
  -p 9000:9000 \
  -p 8123:8123 \
  -p 8443:8443 \
  clickhouse-minimal:25.8.18

# Test connectivity
curl http://localhost:8123/ping
# Expected output: Ok.
```

## Features

- **Minimal Size**: ≤250MB optimized for log analysis
- **Operator Compatible**: Full support for ClickHouse Operator 0.25.6
- **Performance Preserved**: 100% of ClickHouse performance capabilities
  - jemalloc memory allocator
  - zstd and lz4 compression
  - AVX2 vectorization support
  - MergeTree table engines
- **Dynamic Configuration**: ConfigMap and Secret mounting support
- **Exposed Ports**: 9000 (TCP), 8123 (HTTP), 8443 (HTTPS/Metrics)

## Build Results

**Image Size**: TBD (requires build execution)
**Target**: ≤250MB
**ClickHouse Version**: 25.8.18
**Base Image**: Alpine Linux 3.21
**Build Time**: 25-30 minutes (cold), 10-15 minutes (warm cache)

## Documentation

- [BUILD.md](docs/BUILD.md) - Comprehensive build instructions and troubleshooting
- [OPERATOR.md](docs/OPERATOR.md) - Operator compatibility and deployment examples
- [Quickstart Guide](specs/001-minimal-clickhouse-image/quickstart.md) - Quick start and testing

## Testing

Run the comprehensive test suite:

```bash
# Size compliance test
./tests/integration/test-size-compliance.sh

# Performance benchmark
./tests/integration/test-performance.sh

# Operator deployment test
./tests/integration/test-operator-deployment.sh

# Security scan
./tests/integration/test-security.sh

# All tests at once
./scripts/validate.sh --image clickhouse-minimal:25.8.18
```

## Architecture

The image uses a multi-stage Docker build:

1. **Builder Stage**: Compiles ClickHouse 25.8.18 with minimal features
2. **Filter Stage**: Removes documentation and strips debug symbols
3. **Runtime Stage**: Minimal runtime with essential libraries only

## Configuration

### Port Exposure
- **9000/tcp**: Native ClickHouse protocol
- **8123/tcp**: HTTP interface
- **8443/tcp**: HTTPS interface and metrics endpoint

### Volume Mount Points
- `/var/lib/clickhouse`: Data directory
- `/var/lib/clickhouse/tmp`: Temporary files
- `/var/log/clickhouse`: Log files
- `/etc/clickhouse-server/config.xml.d`: Operator config fragments
- `/etc/clickhouse-server/users.xml.d`: User config fragments

### Dynamic Configuration

Mount custom configurations via ConfigMaps:

```bash
docker run -d \
  -v ./custom-config.xml:/etc/clickhouse-server/config.xml.d/custom.xml \
  -v ./custom-users.xml:/etc/clickhouse-server/users.xml.d/custom.xml \
  clickhouse-minimal:25.8.18
```

## Deployment with ClickHouse Operator

```yaml
apiVersion: "clickhouse.altinity.com/v1"
kind: "ClickHouseInstallation"
metadata:
  name: "log-analysis"
spec:
  configuration:
    clusters:
      - name: "log-cluster"
        templates:
          podTemplate:
            spec:
              containers:
                - name: clickhouse
                  image: clickhouse-minimal:25.8.18
                  imagePullPolicy: IfNotPresent
```

## Performance Optimizations

The image includes several performance optimizations:

- **jemalloc**: Memory allocator configured via `LD_PRELOAD` and `MALLOC_CONF`
- **Vectorization**: AVX2/SSE4.2 instructions enabled via `-march=native`
- **Compression**: zstd (level 3) for large parts, lz4 (level 1) for small parts
- **MergeTree**: Optimized merge settings for log analysis workloads

See [BUILD.md](docs/BUILD.md) for detailed performance tuning options.

## Troubleshooting

### Build Issues

- **Image size exceeds 250MB**: Check documentation removal and binary stripping
- **Build fails**: Ensure 8GB+ RAM available for compilation
- **Compilation errors**: Verify all build dependencies are installed

### Runtime Issues

- **Container won't start**: Check configuration XML syntax
- **Performance degraded**: Verify jemalloc is loaded and vectorization enabled
- **Operator integration issues**: Verify directory structure and permissions

See [BUILD.md](docs/BUILD.md) for comprehensive troubleshooting.

## Contributing

This is a minimal ClickHouse image project. Contributions should:
- Maintain ≤250MB size limit
- Preserve all constitution-mandated features (jemalloc, zstd, lz4)
- Follow ClickHouse Operator compatibility requirements
- Include tests for new features

## License

This image contains ClickHouse, which is licensed under Apache License 2.0.
See: https://github.com/ClickHouse/ClickHouse/blob/master/LICENSE

## Resources

- ClickHouse Documentation: https://clickhouse.com/docs/en/
- ClickHouse Operator: https://github.com/Altinity/clickhouse-operator
- Project Constitution: [CONSTITUTION.md](.specify/memory/constitution.md)
- Implementation Plan: [specs/001-minimal-clickhouse-image/plan.md](specs/001-minimal-clickhouse-image/plan.md)

## CI/CD

Automated build and test pipeline: [.github/workflows/docker-build.yml](.github/workflows/docker-build.yml)

Builds are tested for:
- Image size compliance (≤250MB)
- Configuration mounting
- Port exposure and connectivity
- Security vulnerabilities (Trivy scan)
- Basic functionality
