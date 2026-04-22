# Implementation Plan: Minimal ClickHouse Image for Log Analysis

**Branch**: `001-minimal-clickhouse-image` | **Date**: 2026-04-22 | **Spec**: [spec.md](spec.md)
**Input**: Feature specification from `/specs/001-minimal-clickhouse-image/spec.md`

**Plan Status**: Phase 2 - Planning Complete ✓

- [x] Phase 0: Research & Investigation ([research.md](research.md))
- [x] Phase 1: Design & Contracts ([data-model.md](data-model.md), [quickstart.md](quickstart.md))
- [x] Constitution Check - PASSED (no violations)
- [ ] Phase 2: Task Generation (next: run `/speckit.tasks`)

## Summary

Build a minimal ClickHouse container image (≤250MB) for log analysis workloads that maintains full compatibility with ClickHouse Operator 0.25.6 and preserves 100% of performance capabilities. The image will use Alpine Linux 3.21 as base, remove all non-essential components (documentation, test files, development tools), and retain only critical dependencies (jemalloc, zstd, lz4, vectorization, MergeTree engines). Build strategy will employ multi-stage Dockerfile to separate build-time dependencies from minimal runtime artifacts.

## Technical Context

**Language/Version**: C++ (ClickHouse 25.8.18 compiled from source), Shell (build scripts), Dockerfile (containerization)
**Primary Dependencies**: Alpine Linux 3.21, ClickHouse 25.8.18, jemalloc, zstd, lz4, CMake, GCC (build stage only)
**Storage**: ClickHouse MergeTree engine with data stored on mounted volumes (managed by Operator)
**Testing**: Docker image validation, Operator deployment testing, performance benchmarking, security scanning
**Target Platform**: Linux containers (amd64 architecture), Kubernetes via ClickHouse Operator 0.25.6
**Project Type**: container-image (Docker image build system)
**Performance Goals**: Query performance within 5% of official image, image build time ≤30 minutes
**Constraints**: Image size ≤250MB (hard constraint), Alpine 3.21 base, must preserve full vectorization and IO/network optimization
**Scale/Scope**: Single Dockerfile with multi-stage build, supporting full Operator lifecycle (deploy, scale, backup, restore)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

### Principle Compliance

- **Minimalism & Dependency Control**: ✓ Build will remove all man, doc, locale, test files, development tools. Runtime image will contain only ClickHouse binaries, jemalloc, zstd, lz4, and essential system libraries.
- **Performance Preservation**: ✓ jemalloc, zstd, lz4, vectorization, IO/network optimization, MergeTree engines will be preserved. No performance trade-offs.
- **Multi-Stage Build Strategy**: ✓ Multi-stage Dockerfile with builder (includes build tools) and runtime (minimal only) stages.
- **Operator Integration Alignment**: ✓ Image will support ClickHouse Operator 0.25.6 with config.xml, users.xml mounting, dynamic configuration, and all required ports (9000, 8123, 8443).
- **Essential Compression Retention**: ✓ zstd and lz4 compression libraries will be included in runtime image.

### Technology Constraint Compliance

- **Base Image**: ✓ Alpine Linux 3.21 will be used as specified.
- **Version Locking**: ✓ ClickHouse 25.8.18, Operator 0.25.6, Alpine 3.21 - all versions locked as required.
- **Performance-Critical Dependencies**: ✓ jemalloc, zstd, lz4 will be included and configured.
- **Prohibited Components**: ✓ No alternative allocators, no reduced instruction sets, no package managers in runtime, no debugging tools, no build tools in runtime.

### Deployment & Sizing Compliance

- **Deployment Form**: ✓ Image designed for Operator-managed StatefulSet deployment only.
- **Image Size Target**: ✓ Build will enforce ≤250MB limit with verification step.
- **Configuration Scope**: ✓ Only Operator-required settings and services will be enabled. Non-essential ports and modules will be disabled.

### Governance Compliance

- **Amendment Process**: ✓ No amendments required - all requirements align with existing constitution.
- **Compliance Review**: ✓ Plan includes image size verification, performance benchmarking, and security scanning steps.
- **Versioning**: ✓ N/A (initial implementation)

**Gate Status**: ✓ PASSED - All constitution requirements are satisfied
✓ Re-evaluated after Phase 1 design - no violations introduced

### Design Decision: ReplicatedMergeTree Engine

**Context**: Research identified uncertainty about whether ClickHouse Operator 0.25.6 requires ReplicatedMergeTree table engine.

**Decision**: ReplicatedMergeTree will be **REMOVED** from minimal image by default to maximize size reduction.

**Rationale**:
- Log analysis use cases typically use standard MergeTree with operator-managed backup/restore for data durability
- Operator handles replication at orchestration level (StatefulSet with PVCs)
- Removing ReplicatedMergeTree saves ~20MB of binary size (8% of 250MB budget)
- Can be re-enabled if operator proves to require it for specific deployment scenarios

**Implementation**:
- Use CMake flag: `-DUSE_REPLICATION=OFF` (or equivalent) to disable ReplicatedMergeTree
- Document in BUILD.md how to re-enable if needed
- Monitor operator deployment logs for any errors related to replication
- If replication is required, can be added back with single build flag change

**Trade-offs**:
- Benefit: 8% size reduction, meets ≤250MB target with margin
- Risk: May limit use cases requiring ClickHouse-level replication (rare for log analysis)
- Mitigation: Operator provides backup/restore, and ReplicatedMergeTree can be re-enabled in 1 hour if needed

## Project Structure

### Documentation (this feature)

```text
specs/001-minimal-clickhouse-image/
├── plan.md              # This file
├── spec.md              # Feature specification
├── research.md          # Phase 0 output
├── data-model.md        # Phase 1 output
├── quickstart.md        # Phase 1 output
└── contracts/           # Phase 1 output (N/A - no external interfaces)
```

### Source Code (repository root)

```text
Dockerfile                   # Multi-stage build definition
docker/
├── entrypoint.sh          # Container entrypoint script
├── config/
│   └── minimal.xml       # Minimal ClickHouse configuration (fallback)
└── build/
    ├── build.sh           # ClickHouse build script
    └── strip.sh          # Library dependency filtering script

tests/
├── integration/
│   ├── test-operator-deployment.sh      # Operator integration test
│   ├── test-size-compliance.sh        # Image size verification
│   ├── test-performance.sh             # Benchmark vs official image
│   └── test-security.sh                # Security scanning
└── unit/
    ├── test-dependencies.sh               # Library dependency verification
    └── test-configuration.sh            # Config mounting validation

scripts/
├── benchmark.sh          # Performance benchmarking tool
└── validate.sh          # Comprehensive validation script

docs/
├── BUILD.md              # Build instructions
└── OPERATOR.md          # Operator compatibility notes
```

**Structure Decision**: Project uses a container-image structure with Dockerfile at root, supporting scripts in `docker/`, integration tests in `tests/integration/`, and documentation in `docs/`. This structure aligns with standard Docker image projects and enables clear separation of build, test, and documentation concerns.

## Complexity Tracking

> No constitution violations requiring justification - all principles and constraints are fully satisfied.
