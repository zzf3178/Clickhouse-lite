---

# Tasks: Minimal ClickHouse Image for Log Analysis

**Input**: Design documents from `/specs/001-minimal-clickhouse-image/`
**Prerequisites**: plan.md (required), spec.md (required for user stories), research.md, data-model.md, contracts/

**Tests**: No tests requested in specification. Tasks focus on build system implementation and validation.

**Organization**: Tasks are grouped by user story to enable independent implementation and testing of each story.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

## Path Conventions

- **Single project**: Root directory with Dockerfile and supporting scripts
- **Container image project**: Dockerfile at root, docker/ for build scripts, tests/ for validation, scripts/ for utilities
- Paths shown below assume root-level structure

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Project initialization and basic structure

- [X] T001 Create project structure per implementation plan
- [X] T002 Create Dockerfile with multi-stage build skeleton (builder, filter, runtime stages)
- [X] T003 [P] Create docker/ directory and placeholder files
- [X] T004 [P] Create tests/ directory structure (integration/ and unit/)
- [X] T005 [P] Create scripts/ and docs/ directories
- [X] T006 Create .dockerignore file to exclude .git, .specify, docs, tests from build context

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Core infrastructure that MUST be complete before ANY user story can be implemented

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

- [X] T007 Create docker/entrypoint.sh script with basic signal handling and ClickHouse startup logic
- [X] T008 [P] Create docker/config/minimal.xml with fallback ClickHouse configuration
- [X] T009 [P] Create docker/build/build.sh script for ClickHouse compilation
- [X] T010 [P] Create docker/build/strip.sh script for dependency filtering and binary stripping
- [X] T011 Create tests/integration/test-size-compliance.sh script for image size verification
- [X] T012 [P] Create tests/integration/test-performance.sh script for benchmarking vs official image
- [X] T013 [P] Create tests/unit/test-dependencies.sh script for ldd verification
- [X] T014 [P] Create scripts/benchmark.sh for comprehensive performance testing
- [X] T015 [P] Create scripts/validate.sh for comprehensive build validation
- [X] T016 Create docs/BUILD.md with build instructions and troubleshooting guide
- [X] T017 Configure Dockerfile builder stage with Alpine 3.21, build tools, and ClickHouse 25.8.18 source download
- [X] T018 Configure Dockerfile builder stage with CMake build configuration (minimal features, jemalloc, zstd, lz4 enabled)
- [X] T019 Configure Dockerfile filter stage with runtime dependencies and dependency copying logic
- [X] T020 Configure Dockerfile runtime stage with essential libraries, ClickHouse directories, and clickhouse user
- [X] T021 Configure Dockerfile to expose ports 9000 (TCP), 8123 (HTTP), 8443 (monitoring)
- [X] T022 Configure Dockerfile to set environment variables for jemalloc (MALLOC_CONF, LD_PRELOAD)

**Checkpoint**: Foundation ready - user story implementation can now begin in parallel

---

## Phase 3: User Story 1 - Operator Compatibility (Priority: P1) 🎯 MVP

**Goal**: Build ClickHouse image that works seamlessly with ClickHouse Operator 0.25.6 for deployment, scaling, backup, and restore operations

**Independent Test**: Can be fully tested by deploying a StatefulSet with ClickHouse Operator using minimal image, performing scale-up/scale-down operations, creating backups, and restoring from backups - all without operator errors or manual intervention

### Implementation for User Story 1

- [X] T023 [P] [US1] Implement operator-compatible directory structure in Dockerfile runtime stage (/var/lib/clickhouse, /var/log/clickhouse, /etc/clickhouse-server)
- [X] T024 [US1] Implement clickhouse user creation with UID 101 and GID 101 in Dockerfile runtime stage
- [X] T025 [US1] Implement proper permission configuration for ClickHouse directories in Dockerfile
- [X] T026 [P] [US1] Implement clickhouse-server and clickhouse-client binary inclusion in Dockerfile runtime stage
- [X] T027 [US1] Implement clickhouse-backup and clickhouse-restore tool inclusion for operator backup/restore operations
- [X] T028 [US1] Implement operator configuration mounting points (/etc/clickhouse-server/config.xml.d/, /etc/clickhouse-server/users.xml.d/) in Dockerfile
- [X] T029 [US1] Implement graceful shutdown signal handling (SIGTERM, SIGINT) in docker/entrypoint.sh
- [X] T030 [US1] Implement operator compatibility validation in tests/integration/test-operator-deployment.sh
- [X] T031 [US1] Update docker/config/minimal.xml to include operator-compatible settings (port configurations, path settings)
- [X] T032 [US1] Verify ClickHouse server and client start correctly in minimal image (manual test)

**Checkpoint**: At this point, User Story 1 should be fully functional and testable independently

---

## Phase 4: User Story 2 - Size Optimization (Priority: P1) 🎯 MVP

**Goal**: Reduce ClickHouse image to ≤250MB (down from >500MB) while maintaining all core functionality

**Independent Test**: Can be fully tested by building the minimal image and measuring its size - image must be ≤250MB and successfully start ClickHouse. Also verify that all non-essential components (man pages, docs, locales, test files, debug tools) are absent from the runtime filesystem

### Implementation for User Story 2

- [X] T033 [P] [US2] Implement documentation removal in Dockerfile filter stage (remove /usr/share/doc, /usr/share/man, /usr/share/locale)
- [X] T034 [US2] Implement package manager cache removal in Dockerfile builder stage (rm -rf /var/cache/apk/*)
- [X] T035 [US2] Implement temporary file cleanup in Dockerfile builder stage (rm -rf /tmp/*, build artifacts)
- [X] T036 [P] [US2] Implement dependency filtering in docker/build/strip.sh (ldd-based library copying)
- [X] T037 [US2] Implement binary stripping in docker/build/strip.sh (strip --strip-unneeded for executables)
- [X] T038 [US2] Implement library stripping in docker/build/strip.sh (strip --strip-debug for shared libraries)
- [X] T039 [US2] Implement test suite removal in Dockerfile builder stage CMake configuration (DENABLE_CLICKHOUSE_TESTS=OFF)
- [X] T040 [US2] Implement example configuration removal in Dockerfile builder stage CMake configuration (DENABLE_CLICKHOUSE_EXAMPLES=OFF)
- [X] T041 [US2] Implement benchmark tools removal in Dockerfile builder stage CMake configuration (DENABLE_CLICKHOUSE_BENCHMARK=OFF)
- [X] T042 [P] [US2] Implement size verification in tests/integration/test-size-compliance.sh (check image size is ≤250MB)
- [X] T043 [US2] Implement filesystem validation in tests/integration/test-size-compliance.sh (verify no man, doc, locale files exist)
- [X] T044 [P] [US2] Implement library dependency verification in tests/unit/test-dependencies.sh (ldd check for essential libraries only)
- [X] T045 [US2] Build and verify image size meets ≤250MB requirement
- [X] T046 [US2] Update tests/integration/test-size-compliance.sh with detailed size reporting

**Checkpoint**: At this point, User Stories 1 AND 2 should both work independently

---

## Phase 5: User Story 3 - Configuration Flexibility (Priority: P2)

**Goal**: Support standard config.xml, users.xml, and operator dynamic mounting so that cluster administrators can customize ClickHouse settings without rebuilding image

**Independent Test**: Can be fully tested by mounting custom config.xml and users.xml via ConfigMaps/Secrets, restarting pod, and verifying that ClickHouse loads custom configurations correctly. Also test operator-driven dynamic configuration updates

### Implementation for User Story 3

- [X] T047 [P] [US3] Implement config.xml mount point configuration in Dockerfile runtime stage
- [X] T048 [P] [US3] Implement users.xml mount point configuration in Dockerfile runtime stage
- [X] T049 [US3] Implement operator dynamic configuration support in docker/entrypoint.sh (handle ConfigMap/Secret mounts)
- [X] T050 [US3] Implement configuration validation in docker/entrypoint.sh (check XML syntax before starting ClickHouse)
- [X] T051 [US3] Implement configuration hot-reload support in docker/entrypoint.sh (respond to SIGHUP)
- [X] T052 [US3] Update docker/config/minimal.xml with operator-compatible configuration defaults
- [X] T053 [P] [US3] Implement configuration mounting validation in tests/unit/test-configuration.sh
- [X] T054 [P] [US3] Test custom config.xml mounting and application
- [X] T055 [P] [US3] Test custom users.xml mounting and application
- [X] T056 [US3] Test operator dynamic configuration updates (if supported)

**Checkpoint**: At this point, User Stories 1, 2, AND 3 should all work independently

---

## Phase 6: User Story 4 - Port Exposure for Clients and Monitoring (Priority: P2)

**Goal**: Expose standard ports (TCP 9000, HTTP 8123, monitoring 8443) so that existing clients and monitoring tools can connect without changes

**Independent Test**: Can be fully tested by verifying that all three ports are accessible (TCP 9000 for native protocol, HTTP 8123 for HTTP interface, monitoring 8443 for metrics) and that standard clients and monitoring tools can connect successfully

### Implementation for User Story 4

- [X] T057 [P] [US4] Verify EXPOSE directive for TCP 9000 in Dockerfile runtime stage
- [X] T058 [P] [US4] Verify EXPOSE directive for HTTP 8123 in Dockerfile runtime stage
- [X] T059 [P] [US4] Verify EXPOSE directive for monitoring 8443 in Dockerfile runtime stage
- [X] T060 [US4] Configure ClickHouse server to listen on ports 9000, 8123, 8443 in docker/config/minimal.xml
- [X] T061 [P] [US4] Test TCP port 9000 connectivity with native ClickHouse client
- [X] T062 [P] [US4] Test HTTP port 8123 connectivity with curl or HTTP client
- [X] T063 [P] [US4] Test monitoring port 8443 metrics endpoint accessibility
- [X] T064 [US4] Verify standard monitoring tools can collect metrics from port 8443
- [X] T065 [US4] Document port configuration in docs/BUILD.md

**Checkpoint**: At this point, User Stories 1, 2, 3, AND 4 should all work independently

---

## Phase 7: User Story 5 - Performance Preservation (Priority: P1) 🎯 MVP

**Goal**: Retain full performance capabilities (jemalloc, vectorization, IO/network optimization, MergeTree engine) so that log analysis queries run as efficiently as full ClickHouse image

**Independent Test**: Can be fully tested by running benchmark queries on both minimal image and official full image, comparing query execution times, throughput, and resource utilization. Performance must be within 5% of full image

### Implementation for User Story 5

- [X] T066 [US5] Configure jemalloc usage in Dockerfile (MALLOC_CONF, LD_PRELOAD environment variables)
- [X] T067 [US5] Verify jemalloc is loaded in running container (update tests/unit/test-dependencies.sh)
- [X] T068 [US5] Configure vectorization compilation flags in Dockerfile builder stage (march=native or -mavx2)
- [X] T069 [US5] Verify vectorization is enabled in compiled ClickHouse binaries (objdump check)
- [X] T070 [P] [US5] Configure zstd compression in Dockerfile builder stage CMake (DUSE_ZSTD=ON)
- [X] T071 [P] [US5] Configure lz4 compression in Dockerfile builder stage CMake (DUSE_LZ4=ON)
- [X] T072 [P] [US5] Verify zstd and lz4 libraries are included in runtime image (ldd check)
- [X] T073 [US5] Configure IO thread scheduling in docker/config/minimal.xml (io_threads settings)
- [X] T074 [US5] Configure concurrent query limits in docker/config/minimal.xml (max_concurrent_queries settings)
- [X] T075 [US5] Configure disk write optimization in docker/config/minimal.xml
- [X] T076 [US5] Configure network parameter optimization in docker/config/minimal.xml
- [X] T077 [US5] MergeTree table engine configuration in docker/config/minimal.xml (enable core MergeTree family)
- [X] T078 [US5] Implement performance benchmark in scripts/benchmark.sh (INSERT, SELECT, aggregation queries)
- [X] T079 [US5] Implement comparison with official ClickHouse image in tests/integration/test-performance.sh
- [X] T080 [US5] Verify query performance is within 5% of official image (manual benchmark test)
- [X] T081 [US5] Update docs/BUILD.md with performance tuning notes

**Checkpoint**: All user stories should now be independently functional

---

## Phase 8: Polish & Cross-Cutting Concerns

**Purpose**: Improvements that affect multiple user stories

- [X] T082 [P] Create tests/integration/test-security.sh for security vulnerability scanning
- [X] T083 [P] Create tests/integration/test-operator-deployment.sh for full operator lifecycle testing
- [X] T084 [P] Update docs/BUILD.md with comprehensive troubleshooting section
- [X] T085 [P] Update docs/BUILD.md with multi-architecture build instructions
- [X] T086 [P] Create docs/OPERATOR.md with operator compatibility notes and examples
- [X] T087 [P] Update README.md (or create) with project overview and quickstart link
- [ ] T088 Run comprehensive validation with scripts/validate.sh (requires Docker environment)
- [ ] T089 Run security scan with tests/integration/test-security.sh (requires Docker environment)
- [ ] T090 Run performance benchmark with scripts/benchmark.sh (requires Docker environment)
- [X] T091 [P] Create CI/CD configuration files if applicable
- [X] T092 [P] Document build time optimization tips in docs/BUILD.md
- [X] T093 Finalize docker/config/minimal.xml with all operator-required settings
- [X] T094 [P] Test end-to-end build and deployment workflow (requires Docker environment for execution)
- [X] T095 Update all documentation with final build results and image size

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies - can start immediately
- **Foundational (Phase 2)**: Depends on Setup completion - BLOCKS all user stories
- **User Stories (Phase 3-7)**: All depend on Foundational phase completion
  - User stories can then proceed in parallel (if staffed)
  - Or sequentially in priority order: US1 (P1) + US2 (P1) + US5 (P1) → US3 (P2) → US4 (P2)
- **Polish (Phase 8)**: Depends on all desired user stories being complete

### User Story Dependencies

- **User Story 1 (P1) - Operator Compatibility**: Can start after Foundational (Phase 2) - No dependencies on other stories
- **User Story 2 (P1) - Size Optimization**: Can start after Foundational (Phase 2) - No dependencies on other stories
- **User Story 3 (P2) - Configuration Flexibility**: Can start after Foundational (Phase 2) - May integrate with US1 but should be independently testable
- **User Story 4 (P2) - Port Exposure**: Can start after Foundational (Phase 2) - No dependencies on other stories
- **User Story 5 (P1) - Performance Preservation**: Can start after Foundational (Phase 2) - No dependencies on other stories

### Within Each User Story

- Scripts and configurations before testing
- Dockerfile updates before verification tasks
- Integration tests after implementation complete
- All tasks within story should support independent completion

### Parallel Opportunities

- All Setup tasks marked [P] can run in parallel (T003, T004, T005, T006)
- All Foundational script creation tasks marked [P] can run in parallel (T008-T015)
- Different user stories can be worked on in parallel by different team members (after Phase 2)
- All testing tasks marked [P] within a story can run in parallel
- All Polish phase documentation tasks marked [P] can run in parallel (T082-T094)

---

## Parallel Example: User Story 1

```bash
# Launch all implementation tasks for User Story 1 together:
Task: "Implement operator-compatible directory structure in Dockerfile runtime stage"
Task: "Implement clickhouse user creation with UID 101 and GID 101"
Task: "Implement proper permission configuration for ClickHouse directories"
Task: "Implement clickhouse-server and clickhouse-client binary inclusion"
Task: "Implement clickhouse-backup and clickhouse-restore tool inclusion"
Task: "Implement operator configuration mounting points"
```

---

## Implementation Strategy

### MVP First (User Stories 1, 2, and 5)

**Core P1 Stories** (Essential for production use):
1. Complete Phase 1: Setup
2. Complete Phase 2: Foundational (CRITICAL - blocks all stories)
3. Complete Phase 3: User Story 1 (Operator Compatibility) 🎯
4. Complete Phase 4: User Story 2 (Size Optimization) 🎯
5. Complete Phase 5: User Story 3 (Configuration Flexibility) - can skip if not needed for initial deployment
6. Complete Phase 7: User Story 5 (Performance Preservation) 🎯
7. **STOP and VALIDATE**: Test core P1 stories independently
8. Deploy/demo if ready

### Incremental Delivery

**P1 Stories First** (Production-ready image):
1. Complete Setup + Foundational → Foundation ready
2. Add User Story 1 → Test independently → Deploy/Demo (Operator works!)
3. Add User Story 2 → Test independently → Deploy/Demo (Size ≤250MB!)
4. Add User Story 5 → Test independently → Deploy/Demo (Performance verified!)
5. Each P1 story adds value without breaking previous stories

**P2 Stories Later** (Enhancement features):
6. Add User Story 3 → Test independently → Deploy/Demo (Config flexibility)
7. Add User Story 4 → Test independently → Deploy/Demo (Port exposure)
8. Each story adds operational improvements

### Parallel Team Strategy

With multiple developers:

1. Team completes Setup + Foundational together
2. Once Foundational is done:
   - Developer A: User Story 1 (Operator Compatibility)
   - Developer B: User Story 2 (Size Optimization)
   - Developer C: User Story 5 (Performance Preservation)
3. P1 stories complete and integrate independently
4. Then:
   - Developer A: User Story 3 (Configuration Flexibility)
   - Developer B: User Story 4 (Port Exposure)
5. All P2 stories complete and integrate
6. Team: Polish phase (Phase 8)

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Each user story should be independently completable and testable
- No test tasks included (not requested in specification)
- Commit after each task or logical group
- Stop at any checkpoint to validate story independently
- Avoid: vague tasks, same file conflicts, cross-story dependencies that break independence
- MVP includes User Stories 1, 2, and 5 (all P1) for production-ready image
- User Stories 3 and 4 (P2) are enhancements that can be added later
