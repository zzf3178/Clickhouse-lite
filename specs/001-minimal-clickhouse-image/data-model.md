# Data Model: Minimal ClickHouse Image Build

**Feature**: Minimal ClickHouse Image for Log Analysis
**Phase**: 1 - Design & Contracts
**Date**: 2026-04-22

## Build Artifacts

### MinimalImage (Artifact)

**Description**: The final Docker container image artifact containing optimized ClickHouse for log analysis

**Attributes**:
- `image_name`: String (e.g., "clickhouse-minimal:25.8.18")
- `registry`: String (container registry location)
- `digest`: String (SHA256 digest for image verification)
- `size_mb`: Number (final image size in megabytes, must be ≤250)
- `architecture`: String (target CPU architecture, e.g., "amd64")
- `clickhouse_version`: String (ClickHouse version, fixed at "25.8.18")
- `base_image`: String (Alpine version, fixed at "alpine:3.21")
- `build_timestamp`: DateTime (when image was built)
- `git_commit`: String (commit hash of build scripts used)

**Relationships**:
- Contains: `ClickHouseBinary` (one or more)
- Contains: `RuntimeLibrary` (one or more)
- Contains: `ConfigurationTemplate` (zero or more)
- BuiltFrom: `BuildStage` (one)

**Validation Rules**:
- `size_mb` MUST be ≤ 250
- `clickhouse_version` MUST be "25.8.18"
- `base_image` MUST be "alpine:3.21"
- All contained binaries must pass `ldd` dependency verification

---

### BuildStage (Process)

**Description**: One stage of the multi-stage Docker build process

**Attributes**:
- `stage_name`: String (e.g., "builder", "filter", "runtime")
- `base_image`: String (Docker base image for this stage)
- `purpose`: String (what this stage accomplishes)
- `size_mb`: Number (approximate size of this stage layer)
- `output_artifacts`: List of files/directories produced

**Relationships**:
- Produces: `BuildArtifact` (one or more)
- Consumes: `BuildArtifact` (zero or more, from previous stages)

**Validation Rules**:
- Stage name must follow naming convention: "builder", "filter", "runtime"
- Runtime stage must not contain build tools or package managers
- Runtime stage size (final) must be ≤ 250MB

---

### ClickHouseBinary (Artifact)

**Description**: Compiled ClickHouse executable binaries included in the image

**Attributes**:
- `binary_name`: String (e.g., "clickhouse-server", "clickhouse-client")
- `path`: String (absolute path in container, e.g., "/usr/bin/clickhouse-server")
- `size_bytes`: Number (binary size before stripping)
- `stripped_size_bytes`: Number (binary size after stripping)
- `architecture`: String (target CPU architecture)
- `symbol_table_removed`: Boolean (whether debug symbols were stripped)
- `vectorization_enabled`: Boolean (whether AVX/SSE vectorization is compiled in)

**Relationships**:
- DependsOn: `RuntimeLibrary` (one or more)
- BelongsTo: `MinimalImage` (one)
- BuiltFrom: `BuildStage` (one)

**Validation Rules**:
- `binary_name` must be one of: "clickhouse-server", "clickhouse-client", "clickhouse-backup", "clickhouse-restore"
- `stripped_size_bytes` should be 15-25% less than `size_bytes`
- `vectorization_enabled` must be TRUE (constitution requirement)
- All dependencies must be present in container (verified via `ldd`)

---

### RuntimeLibrary (Artifact)

**Description**: Shared library files required by ClickHouse binaries at runtime

**Attributes**:
- `library_name`: String (library filename, e.g., "libjemalloc.so.2")
- `path`: String (absolute path in container, e.g., "/usr/lib/libjemalloc.so.2")
- `size_bytes`: Number (library size before stripping)
- `stripped_size_bytes`: Number (library size after stripping)
- `required_by`: List of binary names that depend on this library
- `is_constitution_mandated`: Boolean (whether this library is required by constitution)

**Relationships**:
- RequiredBy: `ClickHouseBinary` (one or more)
- BelongsTo: `MinimalImage` (one)

**Validation Rules**:
- Constitution-mandated libraries (jemalloc, zstd, lz4) MUST be present
- All libraries must be present in `ldd` output for at least one binary
- `is_constitution_mandated` is TRUE for: "libjemalloc.so.2", "libzstd.so.1", "liblz4.so.1"
- `stripped_size_bytes` should be 5-15% less than `size_bytes`

---

### ConfigurationTemplate (Artifact)

**Description**: Default configuration files included in the image as fallback templates

**Attributes**:
- `config_name`: String (configuration file name)
- `path`: String (absolute path in container, e.g., "/etc/clickhouse-server/config.xml")
- `purpose`: String (what this configuration controls)
- `operator_overridable`: Boolean (whether operator can replace this file via ConfigMap)

**Relationships**:
- BelongsTo: `MinimalImage` (one)
- References: `RuntimeLibrary` (zero or more, e.g., jemalloc configuration)

**Validation Rules**:
- All operator-overridable configs must have `operator_overridable = TRUE`
- All configuration files must be valid XML
- Configuration must enable constitution-mandated features (jemalloc, zstd, lz4)

---

### BuildParameter (Configuration)

**Description**: Build-time parameters used during ClickHouse compilation

**Attributes**:
- `parameter_name`: String (CMake flag name, e.g., "USE_JEMALLOC")
- `value`: String (parameter value, e.g., "1" or "ON")
- `category`: String (feature category: "performance", "compression", "storage", "networking")
- `is_constitution_mandated`: Boolean (whether this parameter is required by constitution)

**Relationships**:
- UsedIn: `BuildStage` (one, specifically the "builder" stage)

**Validation Rules**:
- Constitution-mandated parameters MUST have `is_constitution_mandated = TRUE`
- `value` must be valid CMake parameter value ("0", "1", "ON", "OFF")
- Constitution-mandated parameters: "USE_JEMALLOC=1", "USE_ZSTD=1", "USE_LZ4=1"

---

## State Transitions

### Build Process Workflow

**States**: `Not Started` → `Building Builder Stage` → `Building Filter Stage` → `Building Runtime Stage` → `Size Verification` → `Performance Verification` → `Complete` or `Failed`

**Transitions**:

1. **Not Started → Building Builder Stage**
   - Trigger: User initiates build
   - Action: Execute Dockerfile builder stage
   - Success: Proceed to next state
   - Failure: Transition to `Failed` with error message

2. **Building Builder Stage → Building Filter Stage**
   - Trigger: Builder stage completes successfully
   - Action: Execute Dockerfile filter stage
   - Success: Proceed to next state
   - Failure: Transition to `Failed` with error message

3. **Building Filter Stage → Building Runtime Stage**
   - Trigger: Filter stage completes successfully
   - Action: Execute Dockerfile runtime stage
   - Success: Proceed to next state
   - Failure: Transition to `Failed` with error message

4. **Building Runtime Stage → Size Verification**
   - Trigger: Runtime stage completes
   - Action: Measure final image size
   - Success (size ≤ 250MB): Proceed to next state
   - Failure (size > 250MB): Transition to `Failed` with error message

5. **Size Verification → Performance Verification**
   - Trigger: Size verification passes
   - Action: Run benchmark queries and compare with official image
   - Success (within 5%): Transition to `Complete`
   - Failure (outside 5%): Transition to `Failed` with error message

6. **Complete/Failed → Not Started**
   - Trigger: User initiates new build
   - Action: Reset all state
   - Always: Proceed to `Not Started`

---

## Data Flow

### Build Dependencies

```
ClickHouse Source Code (v25.8.18)
    ↓
Build Stage (Alpine + Build Tools + CMake Configuration)
    ↓ produces
ClickHouse Binaries + Unfiltered Libraries
    ↓
Filter Stage (Alpine + Runtime Deps + Dependency Filtering)
    ↓ produces
Filtered Binaries + Minimal Libraries + Stripped Artifacts
    ↓
Runtime Stage (Alpine + Essential Libraries + ClickHouse Dirs)
    ↓ produces
Minimal Image (≤250MB)
```

### Library Dependency Resolution

```
ClickHouse Binary (e.g., clickhouse-server)
    ↓ (ldd)
Full Dependency List (including indirect deps)
    ↓ (copy-libs.sh)
Essential Dependencies Only
    ↓ (strip --strip-debug)
Stripped Essential Libraries
    ↓
Runtime Image
```

---

## Indexing and Optimization

### Search Indexes
- `MinimalImage`: Index by `image_name`, `registry`, `digest`
- `ClickHouseBinary`: Index by `binary_name`, `path`
- `RuntimeLibrary`: Index by `library_name`, `path`
- `BuildParameter`: Index by `parameter_name`, `category`

### Optimization Considerations
- Binary and library sizes should be cached to speed up build time
- Dependency trees should be memoized across multiple builds
- Image layers should be cached by Docker for faster rebuilds
- Stripping process should be parallelized for large library sets

---

## Validation Matrix

### Artifact-Level Validation

| Artifact Type | Required Attributes | Constitution Constraints | Performance Impact |
|---------------|---------------------|-------------------------|-------------------|
| MinimalImage | size_mb ≤ 250 | Alpine 3.21, ClickHouse 25.8.18 | Startup time, resource usage |
| ClickHouseBinary | vectorization_enabled = TRUE | jemalloc, zstd, lz4 enabled | Query execution speed |
| RuntimeLibrary | is_constitution_mandated for jemalloc/zstd/lz4 | None | Memory allocation, compression speed |
| BuildParameter | is_constitution_mandated correctly set | All constitution-mandated parameters ON | Compile-time optimizations |

### Cross-Artifact Validation
- All `ClickHouseBinary` dependencies must exist in `RuntimeLibrary` list
- All constitution-mandated libraries must have `is_constitution_mandated = TRUE`
- All operator-overridable configurations must have valid mount paths in container
- Total size of all artifacts in `MinimalImage` must be ≤ 250MB
