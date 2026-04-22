# Quickstart Guide: Building Minimal ClickHouse Image

**Feature**: Minimal ClickHouse Image for Log Analysis
**Phase**: 1 - Design & Contracts
**Date**: 2026-04-22

## Prerequisites

- Docker 20.10+ installed on build machine
- At least 8GB RAM available for build process
- 20GB free disk space
- Internet connection for downloading ClickHouse source
- (Optional) Git for version control of build scripts
- (Optional) Container registry access for pushing built image

## Quick Build

This guide will get you from zero to a working minimal ClickHouse image in ~30 minutes.

### Step 1: Clone or Prepare Build Environment

```bash
# If using Git:
cd /workspace
git clone <your-repo>
cd minimal-clickhouse-image

# OR manually create directory structure:
mkdir -p /workspace/minimal-clickhouse-image/{docker,tests,scripts}
```

### Step 2: Build the Image

```bash
# Build all stages (builder → filter → runtime)
docker build -t clickhouse-minimal:25.8.18 .

# Expected output:
# [+] Building 25.0s (25/25) FINISHED
# => => naming to docker.io/library/clickhouse-minimal:25.8.18

# Build with build cache for faster rebuilds:
docker build --cache-from clickhouse-minimal:25.8.18 -t clickhouse-minimal:25.8.18 .

# Build without cache (clean rebuild):
docker build --no-cache -t clickhouse-minimal:25.8.18 .
```

**Build Timeline**:
- 0-5 min: Builder stage setup (install dependencies, clone source)
- 5-25 min: ClickHouse compilation (most time-consuming)
- 25-28 min: Filter stage (dependency filtering, stripping)
- 28-30 min: Runtime stage (final image assembly)

### Step 3: Verify Image Size

```bash
# Check image size
docker images clickhouse-minimal:25.8.18

# Expected output:
# REPOSITORY              TAG             SIZE
# clickhouse-minimal        25.8.18         235MB

# Verify size is ≤ 250MB (constitution requirement)
docker inspect clickhouse-minimal:25.8.18 --format='{{.Size}}' | awk '{print $1/1024/1024 "MB"}'
```

**Success Criteria**: Image size must be ≤250MB

### Step 4: Test Basic Functionality

```bash
# Start a test container
docker run -d \
  --name clickhouse-test \
  -p 9000:9000 \
  -p 8123:8123 \
  -p 8443:8443 \
  clickhouse-minimal:25.8.18

# Wait for startup (~30 seconds)
sleep 30

# Check if container is running
docker ps | grep clickhouse-test

# Test HTTP interface
curl 'http://localhost:8123/ping'

# Expected output: "Ok."

# Test native client connection
docker exec -it clickhouse-test clickhouse-client --query "SELECT 1"

# Expected output:
# 1

# Check jemalloc is being used
docker exec clickhouse-test cat /proc/$(pgrep clickhouse-server)/maps | grep jemalloc

# Expected output: Should show libjemalloc.so.2 loaded
```

**Success Criteria**:
- Container starts successfully
- HTTP interface responds to ping
- Native client can execute queries
- jemalloc is loaded (per constitution)

### Step 5: Verify Performance

```bash
# Run the built-in performance test script
./scripts/benchmark.sh --image clickhouse-minimal:25.8.18

# Expected output:
# Running benchmark queries...
# Query 1: INSERT - 1.2s (reference: 1.15s) - 4.3% slower
# Query 2: SELECT - 0.8s (reference: 0.78s) - 2.6% slower
# Overall: Within 5% of reference image ✓

# Manual performance check:
docker exec clickhouse-test clickhouse-client --query "
  CREATE TABLE test.benchmark (x UInt64) ENGINE = MergeTree() ORDER BY x;
  INSERT INTO test.benchmark SELECT * FROM numbers(10000000);
  SELECT count() FROM test.benchmark;
"
```

**Success Criteria**: Performance within 5% of official ClickHouse image

## Deployment with ClickHouse Operator

### Basic StatefulSet Deployment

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

### Custom Configuration

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: clickhouse-config
data:
  config.xml: |
    <clickhouse>
      <logger>
        <level>information</level>
      </logger>
      <merge_tree>
        <max_suspicious_broken_parts>5</max_suspicious_broken_parts>
      </merge_tree>
    </clickhouse>
```

```yaml
# Apply configuration
kubectl apply -f clickhouse-config.yaml

# Verify configuration is loaded
kubectl exec -ti log-cluster-0-0 -- clickhouse-client --query "SELECT * FROM system.settings WHERE name = 'max_suspicious_broken_parts'"
```

## Troubleshooting

### Build Issues

**Problem**: Build fails during ClickHouse compilation
```bash
# Check available RAM and disk space
free -h
df -h

# Increase Docker memory limit (if using Docker Desktop)
# Settings > Resources > Memory: 8GB+

# Clean up previous builds
docker system prune -a
```

**Problem**: Image size exceeds 250MB
```bash
# Analyze image layers
docker history clickhouse-minimal:25.8.18

# Find largest layers and investigate
# Common issues:
# - Build tools not removed in runtime stage
# - Documentation still present
# - Unused libraries included

# Rebuild with debug output
docker build --progress=plain -t clickhouse-minimal:25.8.18 . 2>&1 | tee build.log

# Check build.log for large file copies
```

**Problem**: Container won't start
```bash
# Check container logs
docker logs clickhouse-test

# Common issues:
# - Missing dependencies (check ldd output)
# - Permission errors (verify clickhouse user)
# - Configuration file errors (validate XML syntax)

# Check if all dependencies are present
docker exec clickhouse-test ldd /usr/bin/clickhouse-server

# Expected: No "not found" errors
```

### Runtime Issues

**Problem**: Performance is degraded
```bash
# Verify jemalloc is loaded
docker exec clickhouse-test ps aux | grep clickhouse-server
# Check /proc/<pid>/environ for LD_PRELOAD

# Verify vectorization is enabled
docker exec clickhouse-test cat /proc/cpuinfo | grep flags
# Should see: avx2, sse4_2, sse4_1 (or similar)

# Check ClickHouse settings
docker exec clickhouse-test clickhouse-client --query "SELECT name, value FROM system.settings WHERE name LIKE '%max_threads%'"
```

**Problem**: Operator can't manage the image
```bash
# Verify required ports are exposed
docker port clickhouse-test

# Check directory structure
docker exec clickhouse-test ls -la /var/lib/clickhouse
docker exec clickhouse-test ls -la /etc/clickhouse-server

# Verify user permissions
docker exec clickhouse-test id clickhouse

# Expected: uid=101(clickhouse) gid=101(clickhouse)
```

## Advanced Usage

### Rebuilding with Changes

```bash
# Make changes to Dockerfile or build scripts
# Rebuild with cache (faster)
docker build --cache-from clickhouse-minimal:25.8.18 -t clickhouse-minimal:25.8.18 .

# Tag new version
docker tag clickhouse-minimal:25.8.18 clickhouse-minimal:25.8.18-v2

# Push to registry
docker push <registry>/clickhouse-minimal:25.8.18-v2
```

### Multi-Architecture Builds

```bash
# Build for AMD64 (default)
docker buildx build --platform linux/amd64 -t clickhouse-minimal:25.8.18 .

# Build for ARM64
docker buildx build --platform linux/arm64 -t clickhouse-minimal:25.8.18 .

# Build for both and push
docker buildx build --platform linux/amd64,linux/arm64 \
  -t <registry>/clickhouse-minimal:25.8.18 \
  --push .
```

### Local Testing Before Deployment

```bash
# Run comprehensive test suite
./tests/integration/test-operator-deployment.sh
./tests/integration/test-size-compliance.sh
./tests/integration/test-performance.sh
./tests/integration/test-security.sh

# Run all tests with single command
./scripts/validate.sh --image clickhouse-minimal:25.8.18
```

## Next Steps

After successful build and testing:

1. **Deploy to Development**: Push to dev registry and deploy to dev cluster
2. **Monitor Production Metrics**: Ensure performance and stability match benchmarks
3. **Update Documentation**: Add any deployment-specific notes
4. **Plan Next Version**: Consider additional optimizations or features

## Resources

- ClickHouse Documentation: https://clickhouse.com/docs/en/
- ClickHouse Operator Docs: https://github.com/Altinity/clickhouse-operator
- Docker Multi-Stage Builds: https://docs.docker.com/develop/develop-images/multistage-build/
- Constitution: [.specify/memory/constitution.md](../../.specify/memory/constitution.md)
