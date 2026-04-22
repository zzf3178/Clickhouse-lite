<!--
Sync Impact Report:
- Version change: Initial → 1.0.0
- Modified principles: None (new constitution)
- Added sections: Core Principles, Technology Constraints, Deployment & Sizing, Governance
- Removed sections: None
- Templates requiring updates:
  - ✅ .specify/templates/plan-template.md - Constitution Check section needs principles
  - ✅ .specify/templates/spec-template.md - Requirements section aligned
  - ✅ .specify/templates/tasks-template.md - Task categorization aligned
- Follow-up TODOs: None
-->

# ClickHouse Minimal Image for Log Analysis Constitution

## Core Principles

### Minimalism & Dependency Control
The final image MUST be minimal with absolutely no extra dependencies, package managers, or debugging tools. Every binary and library included must be justified by operator requirements or performance-critical functionality. This principle is non-negotiable to achieve the ≤250MB size target while maintaining operational integrity.

### Performance Preservation
Performance-critical components MUST be retained without compromise. The image MUST include jemalloc for memory allocation, zstd and lz4 for compression, full vectorization support, and complete IO scheduling, networking, and disk performance capabilities. Trading performance for size is explicitly prohibited.

### Multi-Stage Build Strategy
All builds MUST use a multi-stage approach with distinct builder and runtime stages. The builder stage can include build tools, compilers, and development dependencies, while the runtime stage MUST contain only the minimal set of binaries and libraries required for production operation. This separation is mandatory to achieve size targets while supporting complex builds.

### Operator Integration Alignment
The image configuration MUST contain only the settings and services required by ClickHouse Operator version 0.25.6. All non-essential service ports, modules, and features MUST be disabled. The image is optimized specifically for Operator-managed StatefulSet deployment in Kubernetes environments.

### Essential Compression Retention
The image MUST include zstd and lz4 compression libraries as core dependencies. These are non-negotiable for ClickHouse log analysis workloads where compression directly impacts storage efficiency and query performance.

## Technology Constraints

**Base Image**: Alpine Linux version 3.21 is the only permitted base image. No other distributions or versions are allowed without explicit governance amendment.

**Version Locking**: The following versions are immutable:
- ClickHouse Operator: 0.25.6
- ClickHouse: 25.8.18
- Alpine: 3.21

Version changes require explicit amendment to this constitution.

**Performance-Critical Dependencies**:
- jemalloc (required, non-optional)
- zstd (required, non-optional)
- lz4 (required, non-optional)

**Prohibited Components**:
- Alternative memory allocators (only jemalloc permitted)
- Reduced instruction sets or binary stripping that affects vectorization
- Package managers (apk, apt, yum, etc.) in runtime image
- Debugging tools (gdb, strace, perf, etc.) in runtime image
- Development or build tools in runtime image

## Deployment & Sizing Requirements

**Deployment Form**: The image is designed exclusively for Kubernetes Operator-managed StatefulSet deployments. No standalone or alternative deployment modes are supported.

**Image Size Target**: The final runtime image MUST NOT exceed 250MB. This is a hard constraint measured against the original official image size of >500MB. Compliance verification is mandatory before release.

**Configuration Scope**: Only configuration parameters required by ClickHouse Operator 0.25.6 may be present in the runtime image. All default ClickHouse configurations not used by the Operator MUST be removed or explicitly disabled. This includes:
- Non-essential HTTP ports
- Unnecessary TCP/UDP services
- Unused replication modules (if not required for StatefulSet)
- Optional plugins and extensions

## Governance

This constitution is the authoritative source of truth for all ClickHouse minimal image development. All code changes, build configurations, and release decisions MUST be evaluated against these principles before implementation.

**Amendment Process**:
- Amendments require documented rationale and impact analysis
- Changes to core principles require team consensus and documented approval
- Version changes (operator, ClickHouse, Alpine) require explicit amendment
- Technical constraint additions must be justified by operational necessity

**Compliance Review**:
- All PRs MUST pass manual review for constitution compliance
- Image size compliance MUST be verified before merge
- Performance benchmarks MUST be run after any optimization changes
- Security scanning results MUST not introduce prohibited dependencies

**Versioning**:
- MAJOR: Non-backward-compatible removal or redefinition of core principles
- MINOR: Addition of new principles or substantial expansion of requirements
- PATCH: Clarifications, wording improvements, non-semantic refinements

**Runtime Guidance**: This constitution defines the "what" and "why." Implementation details, build scripts, and deployment configurations should reference this constitution as the authoritative source for decision-making.

**Version**: 1.0.0 | **Ratified**: 2026-04-22 | **Last Amended**: 2026-04-22
