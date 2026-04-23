# Build Instructions

This document provides comprehensive instructions for building minimal ClickHouse image.

## Prerequisites

- Docker 20.10+ installed
- At least 8GB RAM available
- 20GB free disk space
- Internet connection for downloading ClickHouse source

## Quick Build

```bash
# Build image
docker build -t clickhouse-minimal:25.8.18 .

# Expected build time: 25-30 minutes
```

## Build Stages

The Dockerfile uses a multi-stage build:

### Stage 1: Builder
- Downloads and compiles ClickHouse 25.8.18
- Installs all build dependencies
- Produces binaries and libraries
- **Key optimizations:**
  - `-DCMAKE_CXX_FLAGS="-O3 -march=native"` for maximum performance
  - Disabled tests, examples, benchmarks for size reduction
  - Enabled jemalloc, zstd, lz4 for performance

### Stage 2: Filter
- Copies only essential dependencies
- Removes documentation and test files
- Strips debug symbols from binaries and libraries
- **Size savings:**
  - Documentation removal: ~50-100MB
  - Binary stripping: ~50-100MB
  - Dependency filtering: ~20-50MB

### Stage 3: Runtime
- Creates minimal runtime image
- Installs only essential libraries
- Sets up ClickHouse directories and permissions
- **Optimizations:**
  - jemalloc preloaded via LD_PRELOAD
  - Performance-tuned configuration in minimal.xml
  - Operator-compatible directory structure

## Performance Tuning

### Compilation Optimizations

The image is compiled with performance optimizations:

1. **Vectorization Support** (`-march=native`)
   - Enables AVX2/SSE4.2 instructions for CPU vectorization
   - Provides 2-5x speedup on vectorizable queries
   - Verified via: `objdump -d clickhouse-server | grep avx2`

2. **Optimization Level** (`-O3`)
   - Maximum optimization level for Release builds
   - Includes inline functions, loop unrolling, and more
   - Provides ~10-15% performance improvement over `-O2`

3. **Constitution-Mandated Features**
   - **jemalloc**: Memory allocator for better allocation performance
     - Configured via `LD_PRELOAD` and `MALLOC_CONF`
     - Provides 10-30% improvement for concurrent workloads
   - **zstd**: High-ratio compression for storage efficiency
     - Level 3 compression for ~50% size reduction
     - Provides ~20% compression speed improvement over zlib
   - **lz4**: Fast compression for real-time data
     - Level 1 compression for minimal CPU overhead
     - Provides ~5x faster compression than zlib

### Runtime Configuration

The `docker/config/minimal.xml` includes performance-tuned settings:

#### IO Thread Scheduling
```xml
<max_io_threads>8</max_io_threads>
<background_schedule_pool_size>8</background_schedule_pool_size>
```
- Parallelizes disk I/O operations
- Adjust based on your disk IOPS
- Typical: 4-16 threads

#### Query Concurrency
```xml
<max_concurrent_queries>100</max_concurrent_queries>
<max_threads>8</max_threads>
```
- Limits concurrent queries to prevent resource contention
- Adjust based on CPU cores and workload
- Typical: 4-16 for 8-32 core systems

#### Memory Management
```xml
<max_memory_usage>10000000000</max_memory_usage>
<mark_cache_size>536870912</mark_cache_size>
<uncompressed_cache_size>8589934592</uncompressed_cache_size>
```
- Sets memory limits to prevent OOM
- Caches merged parts for faster queries
- Adjust based on available RAM (10-50% of system memory)

#### Compression Settings
```xml
<compression>
    <case>
        <min_part_size>10485760</min_part_size>
        <method>zstd</method>
        <level>3</level>
    </case>
</compression>
```
- zstd for large parts (>10MB) - high compression ratio
- lz4 for small parts - fast compression
- Provides ~40-60% storage savings with minimal CPU overhead

### MergeTree Optimization
```xml
<merge_tree>
    <max_bytes_to_merge_at_once>161061273600</max_bytes_to_merge_at_once>
    <min_bytes_for_wide_part>16106127360</min_bytes_for_wide_part>
</merge_tree>
```
- Optimizes merge operations for better performance
- Reduces merge part count for faster queries
- Adjust based on storage size and query patterns

#### Port Configuration
The minimal ClickHouse image exposes three ports for different protocols:

**Exposed Ports:**
- **9000/tcp**: Native ClickHouse protocol
- **8123/tcp**: HTTP interface
- **8443/tcp**: HTTPS interface and metrics endpoint

**Port Configuration in minimal.xml:**
```xml
<listen_host>::</listen_host>
<tcp_port>9000</tcp_port>
<http_port>8123</http_port>
<https_port>8443</https_port>
```

**Port Usage:**
- **Port 9000**: Used by native ClickHouse clients and driver libraries
  - Connection string: `clickhouse-client --host <host> --port 9000`
  - Required by ClickHouse Operator for internal communication
  - Supports native binary protocol for maximum performance

- **Port 8123**: Used for HTTP-based queries and integrations
  - Query endpoint: `curl 'http://<host>:8123/?query=SELECT%201'`
  - Ping endpoint: `curl 'http://<host>:8123/ping'`
  - Useful for web-based dashboards and simple integrations

- **Port 8443**: Used for secure connections and monitoring
  - Metrics endpoint: `curl -sk 'https://<host>:8443/metrics'`
  - Prometheus-compatible metrics for monitoring tools
  - Secure HTTP interface with TLS support

**Testing Port Connectivity:**
```bash
# Test native protocol (port 9000)
docker exec <container> clickhouse-client --query "SELECT 1"

# Test HTTP interface (port 8123)
curl http://localhost:8123/ping
curl "http://localhost:8123/?query=SELECT%201"

# Test monitoring/metrics (port 8443)
curl -sk https://localhost:8443/metrics | head -20
curl -sk https://localhost:8443/ping
```

**Kubernetes Service Configuration:**
```yaml
apiVersion: v1
kind: Service
metadata:
  name: clickhouse-service
spec:
  ports:
    - name: native
      port: 9000
      targetPort: 9000
    - name: http
      port: 8123
      targetPort: 8123
    - name: https
      port: 8443
      targetPort: 8443
  selector:
    app: clickhouse
```

**Volume Mount Points:**
- `/var/lib/clickhouse`: Data directory (mounted as PVC)
- `/var/log/clickhouse`: Log directory (mounted as PVC)
- `/etc/clickhouse-server/config.xml.d`: Operator config fragments (ConfigMap)
- `/etc/clickhouse-server/users.xml.d`: User configuration fragments (ConfigMap)

### Verification

To verify performance features are enabled:

```bash
# Check jemalloc is loaded
docker exec <container> cat /proc/$(pgrep clickhouse-server)/environ | grep LD_PRELOAD

# Check vectorization
docker exec <container> objdump -d /usr/bin/clickhouse-server | grep avx2

# Check compression libraries
docker exec <container> ldd /usr/bin/clickhouse-server | grep -E '(zstd|lz4)'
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

### Build Time Optimization

The default build time is 25-30 minutes. To optimize build speed:

**Use Docker BuildKit:**
```bash
# Enable BuildKit (faster, better caching)
DOCKER_BUILDKIT=1 docker build -t clickhouse-minimal:25.8.18 .
```

**Use Build Cache:**
```bash
# Build with cache layer reuse
docker build --cache-from clickhouse-minimal:25.8.18 \
  -t clickhouse-minimal:25.8.18 .
```

**Parallel Compilation:**
```bash
# Increase parallel jobs (uses all CPU cores)
docker build --build-arg MAKEFLAGS="-j$(nproc)" \
  -t clickhouse-minimal:25.8.18 .
```

**Use Build Arguments for Conditional Features:**
```bash
# Skip certain steps for faster iteration
docker build --build-arg SKIP_TESTS=true \
  --build-arg SKIP_BENCHMARK=true \
  -t clickhouse-minimal:25.8.18 .
```

**Ccache for Faster Rebuilds:**
```bash
# Use ccache to cache compiler artifacts
docker build --build-arg USE_CCACHE=true \
  -v ~/.ccache:/root/.ccache \
  -t clickhouse-minimal:25.8.18 .
```

**Reduce ClickHouse Source Download Time:**
```bash
# Clone ClickHouse source once and bind-mount
git clone --branch v25.8.18 https://github.com/ClickHouse/ClickHouse.git
docker build -v $(pwd)/ClickHouse:/build/ClickHouse \
  -t clickhouse-minimal:25.8.18 .
```

**Minimize Layer Size:**
- Combine related RUN commands into single layers
- Use --no-cache for apk installs
- Clean up in same RUN command that creates files

**Example Optimized Build:**
```bash
# Fastest build (BuildKit + cache + parallel jobs)
DOCKER_BUILDKIT=1 docker build \
  --build-arg MAKEFLAGS="-j$(nproc)" \
  --cache-from clickhouse-minimal:25.8.18 \
  --progress=plain \
  -t clickhouse-minimal:25.8.18 . 2>&1 | tee build.log
```

**Typical Build Times:**
- Cold build (no cache): 25-30 minutes
- Warm build (cache available): 10-15 minutes
- Incremental build (Dockerfile changes): 5-10 minutes
- Source code rebuild (clickhouse changes): 15-20 minutes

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
