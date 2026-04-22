# Feature Specification: Minimal ClickHouse Image for Log Analysis

**Feature Branch**: `001-minimal-clickhouse-image`
**Created**: 2026-04-22
**Status**: Draft
**Input**: User description: "# 需求规格 ## 功能需求 1. 镜像必须能被 ClickHouse Operator 正常启动、扩容、备份、恢复 2. 支持标准 config.xml、users.xml、operator 动态挂载 3. 支持 TCP 9000 / HTTP 8123 / 监控 8443 ## 体积瘦身需求 1. 移除 man、doc、locale 2. 移除 deb 缓存、apt 缓存、临时文件 3. 移除测试用例、示例配置、多余工具 4. 只保留必要的 lib 依赖（ldd 筛选） 5. 只保留日志分析相关功能，其他的功能能裁就裁 6. 使用 strip 剥离调试信息 ## 性能不可妥协需求 1. 不得关闭： - jemalloc - OS 调度参数（io_threads、max_concurrent_queries） 2. 不得禁用： - 磁盘写入优化 - 网络参数优化 - MergeTree 核心引擎 3. 运行时内存、CPU 策略根据硬件资源进行自动调整"

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Operator Compatibility (Priority: P1)

As a Kubernetes operator administrator, I need the ClickHouse image to work seamlessly with ClickHouse Operator for deployment, scaling, backup, and restore operations so that I can manage log analysis clusters efficiently without custom integration work.

**Why this priority**: This is foundational for production use. Without operator compatibility, the image cannot be deployed or managed in the target Kubernetes environment, making it unusable.

**Independent Test**: Can be fully tested by deploying a StatefulSet with ClickHouse Operator using the minimal image, performing scale-up/scale-down operations, creating backups, and restoring from backups - all without operator errors or manual intervention.

**Acceptance Scenarios**:

1. **Given** the minimal image is deployed via ClickHouse Operator, **When** the operator creates the StatefulSet, **Then** all pods start successfully and become ready within 2 minutes
2. **Given** a running ClickHouse StatefulSet, **When** the operator triggers a scale-up operation, **When** new pods are added, **Then** they start and join the cluster without errors
3. **Given** a running cluster, **When** the operator performs a backup operation, **When** the backup completes, **Then** the backup file is created successfully and can be restored
4. **Given** a backup exists, **When** the operator triggers a restore operation, **When** the restore completes, **Then** the cluster resumes normal operation with all data intact

---

### User Story 2 - Size Optimization (Priority: P1)

As a platform operator, I need the ClickHouse image to be ≤250MB (down from >500MB) so that I can reduce storage costs and accelerate deployment times in my Kubernetes cluster.

**Why this priority**: Image size directly impacts operational costs (registry storage, network bandwidth) and deployment speed (pull time). This is a primary business requirement that must be achieved to justify the effort.

**Independent Test**: Can be fully tested by building the minimal image and measuring its size - the image must be ≤250MB and successfully start ClickHouse. Also verify that all non-essential components (man pages, docs, locales, test files, debug tools) are absent from the runtime filesystem.

**Acceptance Scenarios**:

1. **Given** the minimal image is built, **When** I check the image size, **Then** it is ≤250MB
2. **Given** the minimal image is running, **When** I scan the filesystem, **Then** man, doc, and locale directories do not exist
3. **Given** the minimal image is running, **When** I check installed packages, **Then** test suites, example configs, and extra tools are not present
4. **Given** the minimal image is running, **When** I list shared libraries with ldd, **Then** only essential dependencies for ClickHouse, jemalloc, zstd, and lz4 are present

---

### User Story 3 - Configuration Flexibility (Priority: P2)

As a cluster administrator, I need the image to support standard config.xml, users.xml, and operator dynamic mounting so that I can customize ClickHouse settings without rebuilding the image.

**Why this priority**: Configuration flexibility is essential for tuning and multi-environment deployment. Without it, every configuration change requires image rebuilds, which is operationally inefficient.

**Independent Test**: Can be fully tested by mounting custom config.xml and users.xml via ConfigMaps/Secrets, restarting the pod, and verifying that ClickHouse loads the custom configurations correctly. Also test operator-driven dynamic configuration updates.

**Acceptance Scenarios**:

1. **Given** a running pod with mounted config.xml, **When** I modify the config and restart the pod, **Then** ClickHouse starts with the new configuration applied
2. **Given** a running pod with mounted users.xml, **When** I add a new user definition and restart, **Then** ClickHouse accepts connections from the new user with correct permissions
3. **Given** operator dynamic configuration is enabled, **When** the operator updates configuration via annotations, **When** the configuration is reloaded, **Then** changes take effect without pod restart (for supported settings)

---

### User Story 4 - Port Exposure for Clients and Monitoring (Priority: P2)

As a monitoring system integrator and application developer, I need the image to expose standard ports (TCP 9000, HTTP 8123, monitoring 8443) so that existing clients and monitoring tools can connect without changes.

**Why this priority**: Port compatibility ensures that the minimal image works with the existing ecosystem of ClickHouse clients, monitoring systems, and dashboards. This is P2 because the image can function with custom ports, but standard ports are preferred for operational simplicity.

**Independent Test**: Can be fully tested by verifying that all three ports are accessible (TCP 9000 for native protocol, HTTP 8123 for HTTP interface, monitoring 8443 for metrics) and that standard clients and monitoring tools can connect successfully.

**Acceptance Scenarios**:

1. **Given** a running pod, **When** I attempt a TCP connection on port 9000, **Then** the connection succeeds and I can execute ClickHouse queries
2. **Given** a running pod, **When** I access the HTTP interface on port 8123, **Then** I can execute queries via HTTP and receive responses
3. **Given** a running pod, **When** I query the monitoring endpoint on port 8443, **Then** I receive performance metrics in the expected format
4. **Given** a monitoring agent is configured, **When** the agent scrapes metrics from port 8443, **Then** all standard ClickHouse metrics are available

---

### User Story 5 - Performance Preservation (Priority: P1)

As a data engineer, I need the minimal image to retain full performance capabilities (jemalloc, vectorization, IO/network optimization, MergeTree engine) so that log analysis queries run as efficiently as the full ClickHouse image.

**Why this priority**: Performance cannot be compromised for size reduction. The image is for production log analysis where query speed matters. Any performance regression defeats the purpose of using ClickHouse.

**Independent Test**: Can be fully tested by running benchmark queries on both the minimal image and the official full image, comparing query execution times, throughput, and resource utilization. Performance must be within 5% of the full image.

**Acceptance Scenarios**:

1. **Given** the minimal image is running, **When** I check the memory allocator, **Then** jemalloc is active and in use
2. **Given** the minimal image is running, **When** I run a log aggregation query, **Then** query performance is within 5% of the official image
3. **Given** the minimal image is running, **When** I check configuration, **Then** io_threads and max_concurrent_queries settings are enabled and configurable
4. **Given** the minimal image is running, **When** I create a MergeTree table and insert data, **Then** disk write operations complete without errors and with performance comparable to the full image
5. **Given** the minimal image is running, **When** I test network throughput with parallel queries, **Then** there is no performance degradation compared to the full image

---

### Edge Cases

- What happens when configuration files (config.xml, users.xml) are malformed or contain syntax errors?
- How does the image behave when system resources are severely constrained (e.g., very low memory)?
- What happens if the operator attempts to mount configuration to a path that does not exist in the minimal image?
- How does the image handle incomplete library dependencies after stripping?
- What happens if backup files are corrupted or incomplete during restore operations?
- How does the image respond to rapid scale-up/scale-down cycles with data migration?

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The image MUST support ClickHouse Operator version 0.25.6 for lifecycle management (start, stop, scale, backup, restore)
- **FR-002**: The image MUST expose and accept connections on TCP port 9000 for native protocol clients
- **FR-003**: The image MUST expose and accept connections on HTTP port 8123 for HTTP interface clients
- **FR-004**: The image MUST expose and accept connections on monitoring port 8443 for metrics collection
- **FR-005**: The image MUST support mounting config.xml from external sources (ConfigMaps, Secrets, volumes)
- **FR-006**: The image MUST support mounting users.xml from external sources (ConfigMaps, Secrets, volumes)
- **FR-007**: The image MUST support operator-driven dynamic configuration updates where applicable
- **FR-008**: The image size MUST NOT exceed 250MB when built with optimization flags
- **FR-009**: The image MUST NOT contain man pages, documentation files, or locale files in the runtime filesystem
- **FR-010**: The image MUST NOT contain test suites, example configurations, or development tools
- **FR-011**: The image MUST use strip to remove debug symbols from binaries to reduce size
- **FR-012**: The image MUST include only essential shared library dependencies (verified via ldd) required for ClickHouse, jemalloc, zstd, and lz4
- **FR-013**: The image MUST use jemalloc as the memory allocator (configured via environment variables or ClickHouse settings)
- **FR-014**: The image MUST support IO thread scheduling configuration (io_threads setting)
- **FR-015**: The image MUST support concurrent query limits (max_concurrent_queries setting)
- **FR-016**: The image MUST include zstd compression library for column data compression
- **FR-017**: The image MUST include lz4 compression library for column data compression
- **FR-018**: The image MUST enable full vectorization support for query execution
- **FR-019**: The image MUST enable disk write optimization settings
- **FR-020**: The image MUST enable network parameter optimizations for client connections
- **FR-021**: The image MUST include the MergeTree storage engine and all core table engines used for log analysis
- **FR-022**: The image MUST support automatic memory and CPU strategy adjustment based on detected hardware resources
- **FR-023**: The image MUST be based on Alpine Linux 3.21 as specified in project constitution
- **FR-024**: The image MUST include ClickHouse version 25.8.18 as specified in project constitution
- **FR-025**: The build process MUST use a multi-stage Dockerfile with separate builder and runtime stages
- **FR-026**: The builder stage MAY include build tools and dependencies, but the runtime stage MUST contain only production binaries and libraries
- **FR-027**: The build process MUST remove all package manager caches (apt, apk), temporary files, and build artifacts before final image creation
- **FR-028**: The image MUST preserve all ClickHouse functionality required for log analysis workloads (MergeTree, ReplacingMergeTree, AggregatingMergeTree engines)
- **FR-029**: The image MAY remove optional ClickHouse features not used for log analysis (e.g., ReplicatedMergeTree if not required by operator)
- **FR-030**: Query performance on the minimal image MUST be within 5% of the official full ClickHouse image

### Key Entities

- **Minimal Image Artifact**: The Docker container image built from this specification, containing only essential ClickHouse binaries, libraries, and configuration support
- **Configuration Files**: config.xml and users.xml files that define ClickHouse behavior and user access, mounted externally by the operator
- **Runtime Dependencies**: Shared libraries dynamically linked to ClickHouse server and client binaries, including jemalloc, zstd, lz4, and system libraries
- **Performance Metrics**: Query execution time, throughput, memory usage, and CPU utilization measurements used to validate that performance is preserved
- **Backup Artifacts**: Data files and metadata created by ClickHouse backup operations, stored externally and used for restore procedures

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: Final image size is ≤250MB (50% reduction from original >500MB)
- **SC-002**: Operator can successfully deploy, scale-up, scale-down, backup, and restore ClickHouse clusters using the minimal image without errors
- **SC-003**: Standard ClickHouse clients can connect via TCP 9000, HTTP 8123, and monitoring tools can collect metrics from port 8443
- **SC-004**: Query performance on the minimal image is within 5% of the official full ClickHouse image on equivalent hardware
- **SC-005**: Runtime filesystem contains no man pages, documentation, locales, test files, or development tools
- **SC-006**: jemalloc is confirmed as the active memory allocator in the running image
- **SC-007**: MergeTree table engine and all log analysis table engines are fully functional
- **SC-008**: Configuration changes via config.xml and users.xml take effect without requiring image rebuilds
- **SC-009**: Image build time is reasonable (≤30 minutes on standard build infrastructure)
- **SC-010**: Security scanning shows no critical vulnerabilities introduced by the size optimization process

## Assumptions

- The ClickHouse Operator expects standard ClickHouse directory structure and entry points, which will be preserved in the minimal image
- Backup and restore operations are handled by ClickHouse's built-in tools and the operator, not requiring external utilities in the image
- Log analysis workloads primarily use MergeTree-family engines (MergeTree, ReplacingMergeTree, AggregatingMergeTree) and do not require exotic table engines
- The operator manages configuration files via ConfigMaps and Secrets, which are mounted into the container at runtime
- Hardware auto-detection for memory/CPU strategy is provided by ClickHouse's built-in logic or the operator's configuration
- Alpine Linux 3.21 is compatible with all required ClickHouse and system libraries
- The multi-stage build approach will successfully compile and link ClickHouse on Alpine with all required features
- Network optimization settings and disk write optimization settings do not require additional binaries beyond what ClickHouse itself provides
- Monitoring port 8443 uses standard ClickHouse metrics format compatible with Prometheus and other monitoring systems
- The operator's backup/restore functionality relies on ClickHouse's native mechanisms and does not require additional tools in the image
