# Multi-stage build for minimal ClickHouse image for log analysis
# Target size: ≤250MB
# ClickHouse version: v25.8.18.1-lts
# Build in Ubuntu, Runtime in Alpine

# =============================================================================
# Stage 1: Builder (Ubuntu for better network connectivity)
# Compiles ClickHouse with minimal features
# =============================================================================
FROM ubuntu:22.04 AS builder

# Avoid interactive prompts during package installation
ENV DEBIAN_FRONTEND=noninteractive

# Install build dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake \
    git \
    libicu-dev \
    libjemalloc-dev \
    libzstd-dev \
    liblz4-dev \
    libpoco-dev \
    libssl-dev \
    nasm \
    python3 \
    python3-pip \
    && rm -rf /var/lib/apt/lists/*

# Set working directory
WORKDIR /build

# Copy local ClickHouse source code
COPY ClickHouse/ ClickHouse

# Build ClickHouse v25.8.18.1-lts
RUN cd ClickHouse && \
    mkdir -p build && cd build && \
    cmake .. \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_CXX_FLAGS="-O3 -march=native" \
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
        -DENABLE_CLICKHOUSE_SERVER_BINARY=ON \
        -DENABLE_CLICKHOUSE_CLIENT_BINARY=ON \
        -DCMAKE_INSTALL_PREFIX=/usr && \
    make -j$(nproc) && \
    make install DESTDIR=/output

# =============================================================================
# Stage 2: Filter (Alpine - minimal runtime)
# Copies only essential dependencies and strips binaries
# =============================================================================
FROM alpine:3.22.0 AS filter

# Install runtime-only dependencies
RUN apk add --no-cache \
    libstdc++ \
    libgcc \
    zstd-libs \
    lz4-libs \
    jemalloc \
    poco \
    openssl \
    bash

# Copy build artifacts from Ubuntu builder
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
# Stage 3: Runtime (Alpine - final minimal image)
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
