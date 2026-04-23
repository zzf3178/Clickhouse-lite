#!/bin/bash
# ClickHouse build script for builder stage
# Compiles ClickHouse with minimal features for log analysis

set -e

WORKDIR="/build"
OUTPUT_DIR="/output"

echo "Building ClickHouse 25.8.18..."

# Clone ClickHouse source if not present
if [ ! -d "${WORKDIR}/ClickHouse" ]; then
    echo "Cloning ClickHouse source..."
    cd ${WORKDIR}
    git clone --branch v25.8.18 --depth 1 https://github.com/ClickHouse/ClickHouse.git
fi

cd ${WORKDIR}/ClickHouse
mkdir -p build && cd build

# Configure CMake with minimal feature set
echo "Configuring CMake..."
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
    -DUSE_ODBC=OFF \
    -DUSE_HDFS=OFF \
    -DUSE_S3=OFF \
    -DENABLE_CLICKHOUSE_SERVER_BINARY=ON \
    -DENABLE_CLICKHOUSE_CLIENT_BINARY=ON \
    -DCMAKE_INSTALL_PREFIX=/usr

# Build ClickHouse
echo "Building ClickHouse (this may take 15-25 minutes)..."
make -j$(nproc)

# Install to output directory
echo "Installing ClickHouse..."
make install DESTDIR=${OUTPUT_DIR}

echo "ClickHouse build completed successfully!"
