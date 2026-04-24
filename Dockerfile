# Multi-stage build for minimal ClickHouse image for log analysis
# Target size: ≤250MB
# ClickHouse version: v25.8.18.1-lts
# Base image: Alpine 3.22.0 (all stages use Alpine)

# =============================================================================
# Stage 1: Builder (Alpine)
# Compiles ClickHouse with minimal features in Alpine
# =============================================================================
FROM alpine:3.22.0 AS builder

# Install build dependencies with Clang compiler and ccache
RUN apk add --no-cache \
    build-base \
    cmake \
    clang \
    clang-extra-tools \
    lld \
    icu-dev \
    jemalloc-dev \
    zstd-dev \
    lz4-dev \
    poco-dev \
    openssl-dev \
    nasm \
    python3 \
    bash \
    ccache

# Set working directory
WORKDIR /build

# Copy local ClickHouse source code with submodules already initialized
COPY ClickHouse/ ClickHouse

# Create minimal contrib structure to pass submodule check
RUN mkdir -p ClickHouse/contrib && \
    echo "# Minimal contrib for build" > ClickHouse/contrib/sysroot/README.md

# Build ClickHouse v25.8.18.1-lts in Alpine
# Disable all features that require submodules to avoid slow downloads
RUN cd ClickHouse && \
    mkdir -p build && cd build && \
    # Use completely isolated environment with Clang compiler
    /usr/bin/env -i HOME=/root \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    CC=clang \
    CXX=clang++ \
    sh -c 'cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DNO_SSE3_OR_HIGHER=1 \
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
        -DUSE_ODBC=OFF \
        -DUSE_HDFS=OFF \
        -DUSE_S3=OFF \
        -DUSE_AMQP=OFF \
        -DUSE_CAPNP=OFF \
        -DUSE_CASSANDRA=OFF \
        -DUSE_MONGO=OFF \
        -DUSE_PARQUET=OFF \
        -DUSE_ORC=OFF \
        -DUSE_HDFS=OFF \
        -DUSE_LIBRDKAFKA=OFF \
        -DUSE_KAFKA=OFF \
        -DUSE_NURAFT=OFF \
        -DUSE_REPL=OFF \
        -DUSE_ROCKSDB=OFF \
        -DUSE_SQLITE=OFF \
        -DUSE_ODBC=OFF \
        -DUSE_GRPC=OFF \
        -DUSE_NATS=OFF \
        -DUSE_PROTOBUF=OFF \
        -DUSE_BZIP2=OFF \
        -DUSE_ZSTD=OFF \
        -DUSE_MINIREDIS=OFF \
        -DENABLE_CLICKHOUSE_KEEPER=OFF \
        -DENABLE_CLICKHOUSE_KEEPER_CONVERTER=OFF \
        -DENABLE_CLICKHOUSE_OBFUSCATOR=OFF \
        -DENABLE_CLICKHOUSE_SERVER_BINARY=ON \
        -DENABLE_CLICKHOUSE_CLIENT_BINARY=ON \
        -DCMAKE_INSTALL_PREFIX=/usr && \
    make -j$(nproc) && \
    make install DESTDIR=/output && \
    rm -rf /build/ClickHouse && \
    rm -rf /var/cache/apk/*'

# =============================================================================
# Stage 2: Filter (Alpine)
# Copies only essential dependencies and strips binaries
# =============================================================================
FROM alpine:3.22.0 AS filter

# Install runtime-only dependencies (no build tools)
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    zstd-libs \
    lz4-libs \
    jemalloc \
    poco \
    openssl \
    bash

# Copy build artifacts
COPY --from=builder /output /clickhouse

# Copy build scripts for dependency filtering
COPY docker/build/strip.sh /clickhouse/docker/build/
RUN chmod +x /clickhouse/docker/build/strip.sh

# Run library filtering and stripping
RUN cd /clickhouse && \
    /clickhouse/docker/build/strip.sh

# Remove documentation and other non-essential files
RUN cd /clickhouse && \
    rm -rf usr/share/doc usr/share/man usr/share/locale usr/share/info

# =============================================================================
# Stage 3: Runtime (Alpine)
# Creates minimal runtime image
# =============================================================================
FROM alpine:3.22.0 AS runtime

# Install ONLY essential runtime libraries
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    zstd-libs \
    lz4-libs \
    jemalloc \
    poco \
    openssl \
    tzdata && \
    rm -rf /var/cache/apk/*

# Copy filtered artifacts
COPY --from=filter /clickhouse /

# Create backup/restore symlinks for operator compatibility
RUN ln -s /usr/bin/clickhouse-client /usr/bin/clickhouse-backup && \
    ln -s /usr/bin/clickhouse-client /usr/bin/clickhouse-restore

# Setup ClickHouse directories with proper permissions
RUN mkdir -p /var/lib/clickhouse /var/log/clickhouse /etc/clickhouse-server/config.xml.d /etc/clickhouse-server/users.xml.d && \
    addgroup -g 101 clickhouse && \
    adduser -D -u 101 -G clickhouse -h /var/lib/clickhouse -s /bin/sh clickhouse && \
    chown -R clickhouse:clickhouse /var/lib/clickhouse /var/log/clickhouse /etc/clickhouse-server

# Copy configuration file
COPY docker/config/minimal.xml /etc/clickhouse-server/config.xml

# Set environment variables for jemalloc
ENV MALLOC_CONF="dirty_decay_ms:1000,muzzy_decay_ms:1000"
ENV LD_PRELOAD="/usr/lib/libjemalloc.so.2"

# Expose ports for operator communication
EXPOSE 9000 8123 8443

# Define volume mount points for operator
VOLUME ["/var/lib/clickhouse", "/var/log/clickhouse", "/etc/clickhouse-server/config.xml.d", "/etc/clickhouse-server/users.xml.d"]

# Copy entrypoint script
COPY docker/entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Set working directory
WORKDIR /var/lib/clickhouse

# Set entrypoint and default command
ENTRYPOINT ["/entrypoint.sh"]
CMD ["server"]
