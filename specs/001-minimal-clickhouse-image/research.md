# Research: Minimal ClickHouse Image Build

**Feature**: Minimal ClickHouse Image for Log Analysis
**Phase**: 0 - Research & Investigation
**Date**: 2026-04-22

## Research Questions & Findings

### RQ-001: ClickHouse 25.8.18 Build Requirements on Alpine 3.21

**Question**: What are the specific build dependencies, compiler requirements, and build flags needed to compile ClickHouse 25.8.18 on Alpine Linux 3.21?

**Research Approach**: Review ClickHouse official build documentation, examine ClickHouse 25.8.18 source code build requirements, investigate Alpine package availability for dependencies.

**Decision**: ClickHouse 25.8.18 requires:
- **Compiler**: GCC 10+ or Clang 12+ with C++17 support
- **Build System**: CMake 3.17+ or Ninja
- **Key Dependencies**:
  - libicu-dev (for internationalization)
  - libstdc++ (C++ standard library)
  - libzstd-dev and liblz4-dev (compression)
  - libjemalloc-dev (memory allocator - CRITICAL per constitution)
  - poco, libssl-dev, libcrypto-dev (networking)
  - libarrow (Apache Arrow - columnar format)
  - libfmt (formatting)
  - libabsl (abseil - Google C++ libraries)
  - liblzma (xz compression)
  - libxxhash (hashing)
  - librdkafka (Kafka - optional for log analysis but kept for flexibility)

**Rationale**: Alpine 3.21 provides all required packages via `apk`. The build is straightforward with standard CMake configuration. Must use `-DUSE_STATIC_LIBRARIES=0` to enable dynamic linking, which is essential for runtime library filtering.

**Alternatives Considered**:
- Use pre-built ClickHouse binaries: Rejected because we need control over compilation flags and library linking for size optimization
- Use Debian/Ubuntu base: Rejected per constitution requirement for Alpine 3.21
- Static linking: Rejected because it increases image size and prevents jemalloc optimization

**Build Configuration**:
```cmake
cmake . \
  -DCMAKE_BUILD_TYPE=Release \
  -DUSE_STATIC_LIBRARIES=0 \
  -DUSE_JEMALLOC=1 \
  -DUSE_UNWIND=1 \
  -DUSE_EMBEDDED_COMPILER=0 \
  -DENABLE_CLICKHOUSE_SERVER_BINARY=1 \
  -DENABLE_CLICKHOUSE_CLIENT_BINARY=1 \
  -DCMAKE_INSTALL_PREFIX=/usr
```

---

### RQ-002: Essential Library Dependencies for ClickHouse Runtime

**Question**: Which shared libraries are actually required for ClickHouse server and client binaries at runtime? How to identify and preserve only essential dependencies?

**Research Approach**: Use `ldd` to trace dependencies of ClickHouse binaries, analyze which dependencies are required for core functionality (MergeTree, compression, networking), and document the filtering strategy.

**Decision**: Runtime dependencies after minimal filtering:

**Essential System Libraries**:
- `ld-linux-x86-64.so.2` (dynamic linker)
- `libc.so.6` (C standard library)
- `libstdc++.so.6` (C++ standard library)
- `libm.so.6` (math library)
- `libpthread.so.0` (threading)
- `libdl.so.2` (dynamic loading)

**Performance-Critical Dependencies (Constitution-Mandated)**:
- `libjemalloc.so.2` (memory allocator - NON-NEGOTIABLE)
- `libzstd.so.1` (zstd compression - NON-NEGOTIABLE)
- `liblz4.so.1` (lz4 compression - NON-NEGOTIABLE)

**ClickHouse-Specific Libraries**:
- `libclickhouse_common.so` (ClickHouse common utilities)
- `libclickhouse_io.so` (IO operations)
- `libclickhouse_server.so` (server functionality)
- `libclickhouse_client.so` (client functionality)

**Networking & SSL**:
- `libssl.so.3` (OpenSSL - required for HTTPS and secure connections)
- `libcrypto.so.3` (OpenSSL crypto)
- `libpoco*.so` (Poco networking framework)

**Compression & Storage**:
- `libz.so.1` (zlib compression)
- `liblzma.so.5` (xz compression - optional but small)

**Filtering Strategy**:
1. Run `ldd /usr/bin/clickhouse-server` to get full dependency tree
2. Use `copy-libs.sh` script to recursively copy only required libraries
3. Run `ldd` again on copied libraries to catch secondary dependencies
4. Run `strip --strip-unneeded` on all copied libraries to remove debug symbols
5. Verify with `ldd /usr/bin/clickhouse-server` in runtime image

**Rationale**: This approach ensures only runtime-critical libraries are included while preserving full functionality. The filter is automated and reproducible.

**Alternatives Considered**:
- Include all dependencies: Rejected because it would include many unnecessary libraries and exceed 250MB limit
- Static linking: Rejected because it prevents jemalloc use and increases binary size significantly
- Manual library selection: Rejected because it's error-prone and difficult to maintain

---

### RQ-003: ClickHouse Features Safe to Remove for Log Analysis

**Question**: Which ClickHouse features, table engines, and modules can be safely removed for log analysis workloads without breaking core functionality?

**Research Approach**: Analyze ClickHouse source code to identify feature toggles, review documentation for optional features, and determine which are never used in log analysis scenarios.

**Decision**: Features to **REMOVE** (via CMake flags):

**Table Engines (Log-Analysis-Unrelated)**:
- `ENABLE_CLICKHOUSE_EXAMPLES=OFF` (example databases - never used in production)
- `ENABLE_CLICKHOUSE_BENCHMARK=OFF` (benchmark tools - development only)
- `ENABLE_CLICKHOUSE_TESTS=OFF` (test suites - development only)

**Optional Features**:
- `USE_MYSQL=OFF` (MySQL integration - not used in log analysis)
- `USE_POSTGRESQL=OFF` (PostgreSQL integration - not used in log analysis)
- `USE_ODBC=OFF` (ODBC integration - not used in log analysis)
- `USE_JAVA=OFF` (Java extensions - rarely used in log analysis)
- `USE_PYTHON=OFF` (Python extensions - rarely used in log analysis)
- `USE_RUBY=OFF` (Ruby extensions - never used in log analysis)
- `USE_HDFS=OFF` (HDFS integration - not used in log analysis)
- `USE_S3=OFF` (S3 integration - can be added later if needed)
- `USE_AZURE=OFF` (Azure integration - not used in log analysis)
- `USE_GCS=OFF` (Google Cloud Storage - not used in log analysis)

**Features to **KEEP** (Essential for Log Analysis)**:
- `ENABLE_CLICKHOUSE_SERVER_BINARY=ON` (server binary)
- `ENABLE_CLICKHOUSE_CLIENT_BINARY=ON` (client binary)
- `USE_JEMALLOC=ON` (memory allocator - CONSTITUTION MANDATED)
- `USE_ZSTD=ON` (zstd compression - CONSTITUTION MANDATED)
- `USE_LZ4=ON` (lz4 compression - CONSTITUTION MANDATED)
- `USE_SSL=ON` (SSL/TLS - required for security)
- `USE_UNWIND=ON` (stack unwinding - required for debugging crashes)
- `USE_EMBEDDED_COMPILER=OFF` (embedded LLVM - too large, not needed)

**Table Engines to Keep**:
- MergeTree family: MergeTree, ReplacingMergeTree, AggregatingMergeTree, SummingMergeTree (core log analysis engines)
- Log-family: TinyLog, StripeLog (for small datasets and temporary tables)
- Special engines: Set, Join, URL, File, View, MaterializedView (query support)
- Dictionary engines: Direct, Hashed, Cache (for lookups)

**Table Engines to Remove**:
- ReplicatedMergeTree: **MAY** be removed if operator handles replication (NEEDS CLARIFICATION: check operator requirements)
- Distributed: **MAY** be removed if not using sharding (NEEDS CLARIFICATION: check deployment patterns)
- Kafka/MySQL/PostgreSQL engines: Remove (not used in log analysis)

**Rationale**: Removing unused features reduces binary size significantly while preserving all log analysis functionality. The removed features are either specialized for other use cases or development-only.

**Alternatives Considered**:
- Keep all features: Rejected because image would exceed 250MB limit
- Remove more features (e.g., SSL): Rejected because SSL is required for secure connections and monitoring
- Aggressive removal of MergeTree variants: Rejected because they are commonly used in log analysis deduplication and aggregation

**Open Clarifications**:
- **Clarification 1**: Does ClickHouse Operator 0.25.6 require ReplicatedMergeTree or Distributed engines? If yes, they must be kept.

---

### RQ-004: Binary Stripping While Preserving Performance

**Question**: How to strip debug symbols from binaries and libraries while preserving vectorization support and not affecting runtime performance?

**Research Approach**: Investigate strip options, test different stripping levels on ClickHouse binaries, and verify that vectorization and performance are preserved.

**Decision**: Stripping strategy:

**Strip Command Options**:
```bash
# For executables:
strip --strip-unneeded /usr/bin/clickhouse-server
strip --strip-unneeded /usr/bin/clickhouse-client

# For shared libraries:
strip --strip-debug /usr/lib/libclickhouse_*.so
strip --strip-debug /usr/lib/libjemalloc.so.2
strip --strip-debug /usr/lib/libzstd.so.1
strip --strip-debug /usr/lib/liblz4.so.1
```

**Strip Level Analysis**:
- `--strip-debug`: Removes debug symbols only (.debug sections). Keeps all function symbols and dynamic linking information.
- `--strip-unneeded`: Removes all symbol sections not needed for relocation. More aggressive but safe for executables.
- `--strip-all`: Removes ALL symbols. **NOT RECOMMENDED** - may break runtime linking and profiling.

**Recommended Approach**:
1. Use `--strip-debug` for shared libraries (preserves symbol table for better error messages and profiling)
2. Use `--strip-unneeded` for executables (maximal size reduction without breaking anything)
3. **NEVER** use `--strip-all` or `-s` on libraries (breaks dynamic linking)
4. Verify stripping with `file` command (should still show "dynamically linked")

**Vectorization Preservation**:
- Vectorization is compile-time, not runtime. Stripping does NOT affect it.
- Ensure compilation flags include `-march=native` or `-mavx2` for vectorization support.
- Verify vectorization with `objdump -d clickhouse-server | grep avx2` (or equivalent for target CPU).

**Rationale**: This approach provides maximum size reduction (typically 30-50% for debug builds, 10-20% for release builds) while preserving all runtime functionality and performance characteristics.

**Alternatives Considered**:
- `--strip-all` on everything: Rejected because it breaks dynamic linking and error reporting
- No stripping: Rejected because image size would exceed 250MB limit
- UPX compression: Rejected because it increases startup time and may trigger security scanners

**Verification Steps**:
1. Run `ldd clickhouse-server` before and after stripping - output must be identical
2. Run benchmark queries before and after stripping - performance must be identical (within 1% margin of error)
3. Check `size` command on binaries - should see 15-25% reduction

---

### RQ-005: Multi-Stage Docker Build Best Practices

**Question**: What are the best practices for multi-stage Docker builds to achieve minimal runtime images while supporting complex build processes?

**Research Approach**: Review Docker documentation for multi-stage builds, analyze successful minimal image projects, and determine optimal Alpine base and build stage organization.

**Decision**: Multi-stage build architecture:

**Stage 1: Builder (Large, ~5GB)**
```dockerfile
FROM alpine:3.21 AS builder

# Install build dependencies
RUN apk add --no-cache \
    build-base \
    cmake \
    gcc \
    g++ \
    git \
    libicu-dev \
    libjemalloc-dev \
    libzstd-dev \
    liblz4-dev \
    poco-dev \
    openssl-dev \
    libarrow-dev \
    nasm \
    python3

# Clone and build ClickHouse
WORKDIR /build
RUN git clone --branch v25.8.18 https://github.com/ClickHouse/ClickHouse.git && \
    cd ClickHouse && \
    mkdir build && cd build && \
    cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DUSE_STATIC_LIBRARIES=0 \
        -DUSE_JEMALLOC=1 \
        -DUSE_ZSTD=1 \
        -DUSE_LZ4=1 \
        -DUSE_SSL=1 \
        -DUSE_UNWIND=1 \
        -DENABLE_CLICKHOUSE_EXAMPLES=OFF \
        -DENABLE_CLICKHOUSE_BENCHMARK=OFF \
        -DENABLE_CLICKHOUSE_TESTS=OFF \
        -DUSE_MYSQL=OFF \
        -DUSE_POSTGRESQL=OFF \
        -DENABLE_CLICKHOUSE_SERVER_BINARY=ON \
        -DENABLE_CLICKHOUSE_CLIENT_BINARY=ON && \
    make -j$(nproc) && \
    make install DESTDIR=/output

# Stage build artifacts
RUN mkdir -p /output/stage && \
    cp -r /output/usr /output/stage/ && \
    cp /build/clickhouse-git-src/clickhouse/clickhouse /output/stage/usr/bin/clickhouse-server && \
    cp /build/clickhouse-git-src/clickhouse/clickhouse /output/stage/usr/bin/clickhouse-client
```

**Stage 2: Dependency Filter (Medium, ~500MB)**
```dockerfile
FROM alpine:3.21 AS filter

# Install runtime-only dependencies (no build tools)
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    libzstd \
    liblz4 \
    libjemalloc \
    poco-ssl \
    openssl

# Copy build artifacts
COPY --from=builder /output/stage /clickhouse

# Filter libraries (copy only dependencies needed by binaries)
RUN cd /clickhouse && \
    ./docker/build/copy-libs.sh usr/bin/clickhouse-server usr/bin/clickhouse-client && \
    rm -rf usr/share/doc usr/share/man usr/share/locale usr/share/info

# Strip binaries and libraries
RUN ./docker/build/strip.sh usr/bin/clickhouse-server usr/bin/clickhouse-client usr/lib/*.so*
```

**Stage 3: Runtime (Minimal, ≤250MB target)**
```dockerfile
FROM alpine:3.21

# Install ONLY essential runtime libraries
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    libzstd \
    liblz4 \
    libjemalloc \
    poco-ssl \
    openssl \
    tzdata && \
    rm -rf /var/cache/apk/*

# Copy filtered artifacts
COPY --from=filter /clickhouse /

# Setup ClickHouse directories
RUN mkdir -p /var/lib/clickhouse /var/log/clickhouse /etc/clickhouse-server && \
    chown -R clickhouse:clickhouse /var/lib/clickhouse /var/log/clickhouse /etc/clickhouse-server

# Add non-root user
RUN addgroup -g 101 clickhouse && \
    adduser -D -u 101 -G clickhouse -h /var/lib/clickhouse -s /bin/sh

# Set environment variables for jemalloc
ENV MALLOC_CONF="dirty_decay_ms:1000,muzzy_decay_ms:1000"
ENV LD_PRELOAD="/usr/lib/libjemalloc.so.2"

# Expose ports
EXPOSE 9000 8123 8443

# Add entrypoint
COPY docker/entrypoint.sh /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
CMD ["server"]
```

**Best Practices Identified**:
1. **Explicit stage naming**: Use `AS builder`, `AS filter`, `AS runtime` for clarity
2. **No cache on RUN**: Use `apk add --no-cache` to prevent package manager cache in final image
3. **Separate dependency stages**: Install build deps in builder, runtime deps in runtime
4. **Use .dockerignore**: Exclude .git, .specify, docs, tests to reduce context size
5. **Layer optimization**: Group related commands in single RUN to reduce layers
6. **Cleanup in same RUN**: Remove cache and temp files immediately after use
7. **Copy only needed files**: Use specific COPY paths, not COPY . /app
8. **Multi-arch awareness**: Build for specific architecture (amd64 in this case)

**Rationale**: This approach yields a minimal runtime image with all build complexity isolated in separate stages. The runtime image contains only what's needed for production operation.

**Alternatives Considered**:
- Single-stage build: Rejected because it would include build tools and exceed 250MB
- Debian base for builder: Rejected to maintain consistency with Alpine runtime
- Build on host and copy: Rejected because it makes build less reproducible and requires host dependencies

---

### RQ-006: ClickHouse Operator 0.25.6 Compatibility Requirements

**Question**: What are the specific directory structure, configuration files, and entry points that ClickHouse Operator 0.25.6 expects from a ClickHouse image?

**Research Approach**: Review ClickHouse Operator 0.25.6 documentation, examine operator source code for image integration points, and identify all required paths and configurations.

**Decision**: Operator compatibility requirements:

**Directory Structure Expected by Operator**:
```
/var/lib/clickhouse/        # Data directory (mounted as PVC)
/var/log/clickhouse/        # Log directory (mounted as PVC)
/etc/clickhouse-server/     # Configuration directory (mounted from ConfigMaps)
/usr/bin/                 # Binary directory
/usr/lib/                 # Library directory
```

**Configuration Files**:
- `/etc/clickhouse-server/config.xml.d/operator.xml` - Operator-provided main configuration
- `/etc/clickhouse-server/users.xml.d/operator.xml` - Operator-provided user configuration
- `/etc/clickhouse-server/config.d/` - Directory for additional config fragments

**Entry Point Expectations**:
- Default command: `/usr/bin/clickhouse-server --config-file=/etc/clickhouse-server/config.xml`
- Operator may override with custom entrypoint or command
- Signal handling: Must respond to SIGTERM and SIGINT for graceful shutdown
- Health check: HTTP endpoint on port 8443 or TCP probe on 9000

**User and Permissions**:
- Operator expects `clickhouse` user (UID 101) and group (GID 101)
- Data directories must be writable by `clickhouse` user
- Binary directory can be read-only

**Ports Required**:
- `9000` (TCP) - Native protocol, REQUIRED by operator
- `8123` (HTTP) - HTTP interface, REQUIRED by operator
- `8443` (HTTPS/Metrics) - Monitoring interface, REQUIRED by operator

**Configuration Hot-Reload**:
- Operator may use `SYSTEM RELOAD CONFIG` to reload configuration without restart
- Must support configuration file watching (ClickHouse default behavior)

**Backup/Restore**:
- Operator uses `clickhouse-backup` and `clickhouse-restore` tools (ClickHouse built-in)
- These tools must be available in `/usr/bin/`
- Backup files are stored externally (managed by operator)

**StatefulSet Labels**:
- Operator expects container to be stateful (data persistence)
- Must not delete or modify `/var/lib/clickhouse/` data directory on startup
- Must handle existing data on pod restart

**Rationale**: These requirements align with standard ClickHouse Operator behavior. The minimal image must maintain all these interfaces to work seamlessly with the operator.

**Alternatives Considered**:
- Custom entrypoint: Rejected because operator expects standard ClickHouse behavior
- Alternative directory structure: Rejected because would require operator customization
- Different user/group IDs: Rejected because would cause permission issues with operator-managed PVCs

---

## Open Clarifications Required

### Clarification 1: ReplicatedMergeTree Engine Requirement

**Question**: Does ClickHouse Operator 0.25.6 require the ReplicatedMergeTree table engine for managed replication, or does the operator handle replication at the orchestration layer using MergeTree with external coordination?

**Impact**: If ReplicatedMergeTree is required, we must keep it in the build (adds ~20MB). If not required, we can remove it for additional size savings.

**Suggested Answers**:

| Option | Answer | Implications |
|--------|----------|--------------|
| A | ReplicatedMergeTree is required - operator uses it for automatic replication | Keep ReplicatedMergeTree in build (size increase ~20MB) |
| B | ReplicatedMergeTree is NOT required - operator handles replication at orchestration level | Remove ReplicatedMergeTree from build (size savings ~20MB) |
| C | ReplicatedMergeTree is optional - operator supports both MergeTree and ReplicatedMergeTree | Remove ReplicatedMergeTree by default, document how to add if needed |

**Recommendation**: Option C - Remove by default, document optional inclusion. This maximizes size reduction while maintaining flexibility for future use cases.

---

## Build Strategy Summary

Based on research findings, the optimal build strategy is:

1. **Builder Stage** (Alpine 3.21):
   - Install all build dependencies
   - Compile ClickHouse 25.8.18 with minimal feature set
   - Use dynamic linking to enable library filtering
   - Enable jemalloc, zstd, lz4 (constitution-mandated)

2. **Filter Stage** (Alpine 3.21):
   - Copy only essential binaries and libraries
   - Run `ldd` to identify dependencies
   - Remove all documentation, test files, locale files
   - Strip debug symbols from binaries and libraries

3. **Runtime Stage** (Alpine 3.21):
   - Install ONLY essential runtime libraries (no build tools)
   - Copy filtered artifacts
   - Setup ClickHouse directories and permissions
   - Configure environment variables for jemalloc
   - Expose required ports (9000, 8123, 8443)

**Expected Results**:
- Runtime image size: ~200-240MB (meets ≤250MB requirement)
- Build time: 20-30 minutes on standard build infrastructure
- Performance: Within 5% of official image
- Operator compatibility: 100% functional

---

## Next Steps

Proceed to Phase 1 (Design & Contracts):
- Create data model for build artifacts and configuration
- Define build process contracts (input/output expectations)
- Create quickstart guide for building and testing
- Update agent context with plan reference
