# Documentation Index

This directory keeps the active documentation for the current legacy-core SDK migration and verification work.

## Current References

- The adjacent `terra-sdk/` repository owns current sources, root CMake modules,
  SDK tests, and the remaining migration phases.
- [Legacy Core Architecture Panorama](LEGACY_CORE_ARCHITECTURE.md): end-to-end map of viewer, nav3d, builders, services, Ratman, CBDAM, Geo, and SL dependencies.
- [Architecture](ARCHITECTURE.md): short architecture entry point that links to the current panorama.
- [Build System](BUILD_SYSTEM.md): Docker, CMake, qmake, output layout, and build caveats.
- [CMake Migration Plan](CMAKE_MIGRATION_PLAN.md): original additive qmake-to-CMake implementation plan, retained for decision history.
- [CMake Migration Round Report](CMAKE_MIGRATION_ROUND_REPORT.md): process report for the current CMake migration round, including scope, flow, validation evidence, commits, and remaining boundaries.
- [CMake Migration Status](CMAKE_MIGRATION_STATUS.md): current additive CMake checkpoint, validation evidence, known boundaries, and next steps.
- [CMake Migration Verification](CMAKE_MIGRATION_VERIFICATION.md): full and targeted verification commands for additive CMake migration work.
- [qmakeconfig to CMake Mapping](QMAKECONFIG_CMAKE_MAPPING.md): Phase 1 mapping from legacy qmakeconfig responsibilities to additive CMake modules.
- [Ratman Base SDK Readiness](RATMAN_BASE_SDK_READINESS.md): base module dependency audit for platform-neutral SDK refactoring.
- [Artifacts](ARTIFACTS.md): installed binaries, libraries, headers, qmake files, and Apache module outputs.
- [API](API.md): service API notes for `mod_vicrepo` and `mod_victms`.
- [Verification](VERIFICATION.md): service and viewer verification commands.
- [Viewer Baseline Specification](VIEWER_BASELINE_SPEC.md): verification baseline contract for `vic_cbdam_viewer`.
- [Viewer Baseline Plan](viewer_baseline/PLAN.md): implementation plan for the viewer baseline.
- [Viewer Baseline Usage](viewer_baseline/USAGE.md): how to build, run, and review the viewer baseline.

## Archive

Historical WS-BDAM web-service plans, research notes, and source papers are kept under `archive/ws-bdam/`. They are useful background material, but they are not part of the current SDK migration execution path.
