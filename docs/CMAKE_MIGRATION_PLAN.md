# CMake Migration Plan

> **Monorepo checkpoint (2026-07-11):** Physical history import and the
> integrated CMake build now live in the adjacent `terra-sdk/` repository. This
> document preserves the original additive migration plan and its decision
> history. Current paths and remaining phases are defined by
> `terra-sdk/docs/MONOREPO_MIGRATION.md` and
> `terra-sdk-web/docs/CMAKE_MIGRATION_STATUS.md`. References below to a CMake
> root under `terra-sdk-web` describe the pre-monorepo checkpoint.

## Goal

Build a gradual, reversible migration from the current qmake-based Ratman/CBDAM workspace to CMake while preserving the existing Docker build environment and viewer verification gates. The migration must not change the current source layout or break qmake before CMake covers the same targets.

## Refactoring Scope

This migration wave is intentionally limited to project-level build modernization:

- Continue using the current Docker build environment, datasets, and viewer/nav3d verification scripts.
- Migrate in dependency order, starting with qmakeconfig-equivalent CMake modules, then `ratman/base`, then Ratman/CBDAM core libraries, then builders, services, and Qt viewer applications.
- Keep qmake fully usable until each target has equivalent CMake build coverage and regression validation.
- Do not introduce a compatibility layer, move source directories, rename modules, or remove Qt dependencies from core libraries in the same step as build-system migration.

## Principles

- Docker remains the official reproducible build environment during the migration.
- `build/build.sh` and the existing qmake projects remain the source of truth until a CMake target has equivalent build and validation coverage.
- CMake work is additive first: new files may mirror qmake behavior, but must not remove qmake includes, `.pro` files, or qmakeconfig.
- Do not introduce a source compatibility layer or move directories in this phase.
- Remove Qt dependencies from non-UI libraries only after CMake can build and test the affected target.
- Each migration step must have a rollback path: disable the CMake target and continue using qmake.

## Current Dependency Direction

```text
spacelib/sl
  -> ratman/base
  -> ratman core libraries
  -> CBDAM / Geo / VFS / texture and terrain modules
  -> builders, services, viewer, nav3d
```

`spacelib` already has CMake. `ratman` is still organized around qmake and qmakeconfig. `terra-sdk-web` owns Docker orchestration, build scripts, datasets, deployment helpers, and verification tooling. The migration direction is therefore build-system first: keep the existing source tree and qmake projects intact, then add CMake targets and tests that prove the same behavior from the bottom of the dependency graph upward.

## Phase Acceptance Rules

A phase is considered implemented only when all of the following are true:

- The CMake target or helper exists and builds inside the Docker image.
- qmake still builds the same legacy target without source or project removal.
- The target is listed in `build/cmake_artifacts.tsv` as `qmake` parity or explicitly `cmake-only`.
- The helper-generated CMake artifact registry matches the hand-authored artifact manifest.
- `build/check_cmake_artifacts.sh` covers the artifact or documents why parity is not yet meaningful.
- `build/check_cmake_install_artifacts.sh` covers staged install output layout for manifest-listed artifacts.
- Service/module CMake targets have a targeted runtime smoke when Apache/runtime behavior is in the current phase scope.
- The required regression command for that phase has passed and the evidence is recorded in `docs/CMAKE_MIGRATION_STATUS.md`.

The current checkpoint is a vertical validation slice across helpers, base/core libraries, selected apps, and one service module. It proves the migration machinery and gate, but it does not mean later phases are complete or that qmake/qmakeconfig can be removed. Future work should continue in dependency order from the lowest affected layer upward.

## Migration Phases

### Phase 0: Non-Breaking CMake Entry

Add a top-level CMake smoke entry under `terra-sdk-web` that only configures the migration workspace, reports dependency availability, and builds a no-op smoke target. This proves the Docker image can run CMake without changing qmake behavior.

Validation:

```bash
cd terra-sdk-web
bash build/build_cmake.sh
bash build/build.sh
VIEWER_TIMEOUT_SECONDS=25 bash build/verify_viewer_1k_smoke.sh
```

### Phase 1: Replace qmakeconfig Functionality by CMake Modules

Mirror qmakeconfig responsibilities in CMake modules:

- compiler options and feature macros;
- dependency discovery for Qt, OpenGL, GLEW, GDAL, CURL, MPI, Berkeley DB, and Apache/APXS;
- install layout matching `workspace_old/output`;
- helper functions for libraries, apps, plugins, and service modules.

qmakeconfig remains in place and qmake must still build successfully.

Initial implementation checkpoint:

- `cmake/CompilerOptions.cmake` mirrors the qmake default build type, large-file macros, release optimization flags, and lib32/lib64 macros.
- `cmake/InstallLayout.cmake` keeps `bin`, `lib64`, `include`, and `share` under `workspace_old/output`.
- `cmake/Dependencies.cmake` reports current Docker dependency availability and exposes additive dependency targets such as `terra_sdk_sl`, `terra_sdk_curl`, `terra_sdk_zlib`, `terra_sdk_mpi`, `terra_sdk_qt_core`, `terra_sdk_qt_xml`, `terra_sdk_qt_network`, `terra_sdk_qt_opengl`, `terra_sdk_qt_printsupport`, `terra_sdk_opengl`, `terra_sdk_glew`, `terra_sdk_shp`, `terra_sdk_db4`, and `terra_sdk_apxs`.
- `cmake/TargetHelpers.cmake` provides reusable helpers for legacy `vic_*` static libraries, executables, and future module-style outputs such as Apache modules.
- `cmake/RatmanBaseTargets.cmake` builds the first low-level additive targets, including `vic_base_math`, `vic_base_xml`, `vic_base_img`, `vic_base_curlstream`, `vic_base_fetcher`, `vic_base_qxml`, `vic_base_mpi`, `vic_base_gl`, and `vic_base_persistent`, while keeping qmake as the authoritative build.
- `cmake/RatmanCoreTargets.cmake` starts the next layer with additive targets for `vic_core_vfs`, `vic_core_geo_base`, `vic_core_geo_srs`, `vic_core_geo_builder`, `vic_core_cbdam_geo`, `vic_core_cbdam_base`, and `vic_core_ratman`.
- `cmake/RatmanAppTargets.cmake` starts the application layer with additive targets `vic_app_geo_raster_quadtree_builder`, `vic_app_cbdam_mpi_builder`, `vic_app_cbdam_viewer`, and `vic_app_ratman_nav3d`. These targets keep legacy executable output names such as `vic_geo_raster_quadtree_builder`, `vic_cbdam_viewer`, and `vic_ratman_nav3d`.
- `build/cmake_artifacts.tsv` is the machine-readable artifact manifest. Each additive target must be represented there as qmake-parity or CMake-only before it can be considered covered by migration verification.
- `build/validate_cmake_artifacts_manifest.sh` validates the manifest contract independently of build outputs.
- `build/check_cmake_artifacts.sh` reads the artifact manifest and verifies that each additive CMake archive or executable has a matching qmake-installed artifact in `workspace_old/output`, or is explicitly marked as CMake-only.
- build/check_cmake_install_artifacts.sh runs cmake --install into viewer_verify_output/cmake_install_stage and verifies install-tree artifacts against the manifest without replacing qmake output.
- `build/build_cmake.sh` now builds `spacelib/sl` first inside the same Docker image and passes the resulting `libsl.a` and headers into the migration CMake configure step. This removes the hidden dependency on a previous qmake/full-build run while leaving the qmake build unchanged.
- `docs/QMAKECONFIG_CMAKE_MAPPING.md` records the Phase 1 responsibility map from qmakeconfig files to additive CMake modules and identifies historical optional dependencies that are not yet part of the active migration slice.

Current caveat: `vic_base_fetcher`, `vic_base_qxml`, `vic_core_cbdam_base`, and `vic_core_ratman` intentionally mirror existing Qt/OpenGL usage. They are not the final SDK shape; later phases must replace or isolate Qt and rendering dependencies from non-UI core libraries behind focused tests. The CMake `vic_core_ratman` target follows the current qmake default and does not enable the optional `ITEM3D`/OpenSceneGraph branch.

### Phase 2: Import spacelib as the Foundation Target

Use the existing `spacelib` CMake project as the foundation target for the migration build. The current implementation keeps it as a separately configured Docker step under `/wksp/build/sl`, then passes:

```text
TERRA_SDK_SL_INCLUDE_DIR=/wksp/src/spacelib/src
TERRA_SDK_SL_LIBRARY=/wksp/build/sl/src/sl/libsl.a
```

to the top-level migration CMake project. This is intentionally less invasive than `add_subdirectory` because the upstream `spacelib` CMake project writes generated configuration into its own source tree and has legacy global targets. A future cleanup may replace the explicit build step with an imported target or a modernized `spacelib` package once that change can be validated in the `spacelib` repository itself.

Validation adds spacelib build and tests where available, followed by the full Docker qmake build.

### Phase 3: CMake ratman/base Libraries One by One

Start with the lowest-level non-UI libraries under `ratman/base`. For each library:

- `docs/RATMAN_BASE_SDK_READINESS.md` classifies base modules by SDK-readiness and identifies which modules must remain adapters or rendering support during the build-system migration.
- `cmake/RatmanSdkSmokeTests.cmake`, `tests/base/sdk_base_math_xml_smoke.cpp`, `tests/base/sdk_base_img_smoke.cpp`, `tests/base/sdk_base_curlstream_smoke.cpp`, `tests/base/sdk_base_qxml_smoke.cpp`, `tests/base/sdk_base_fetcher_smoke.cpp`, `tests/base/sdk_base_persistent_smoke.cpp`, `tests/base/sdk_base_mpi_smoke.cpp`, `tests/base/sdk_base_gl_smoke.cpp`, `tests/core/sdk_geo_tilemap_smoke.cpp`, `tests/core/sdk_geo_victms_smoke.cpp`, `tests/core/sdk_geo_srs_smoke.cpp`, `tests/core/sdk_geo_builder_smoke.cpp`, `tests/core/sdk_vfs_repository_smoke.cpp`, `tests/core/sdk_cbdam_repository_smoke.cpp`, `tests/core/sdk_cbdam_geo_smoke.cpp`, and `tests/core/sdk_ratman_core_smoke.cpp` add the first CMake-only SDK smoke tests for high-readiness base math/XML behavior, including scalar functor solver lifecycle, bounded scatter search and differential evolution minimizer behavior, Nelder-Mead minimizer header/single-step behavior, XML traversal, typed/default/vector attribute conversion, and parse-error reporting, selected `vic_base_img` image storage/quadtree processing behavior, `vic_base_curlstream` URL/local stream adapter behavior, `vic_base_qxml` Qt XML database adapter behavior, `vic_base_fetcher` lifecycle/text decode behavior, Berkeley DB-backed persistent map behavior, single-process MPI runtime behavior, GL font metric behavior, platform-neutral Geo/TMS tilemap profile defaults, descriptions, and validation, VICTMS tile naming and TMS root/service/TileMap resource parsing, Geo SRS parsing/unit/coordinate transformation behavior, Geo builder path/tile/transform utilities, VFS repository/local-file behavior, CBDAM base topology/repository/storage helpers, CBDAM Geo external sampler and mosaic empty/overlap priority behavior, and Ratman core string/camera-oriented position behavior. The smoke executables are also registered with CTest so later SDK tests can use the standard CMake test entry.

- add a CMake target with the same public headers and linked dependencies;
- keep the qmake project unchanged;
- compare installed headers/libraries against qmake output;
- remove Qt usage only when the target can be validated independently.

### Phase 4: CMake Core Ratman/CBDAM Libraries

Migrate VFS, Geo, terrain, texture, CBDAM, and Ratman core libraries in dependency order. This phase should begin extracting SDK-level tests for platform-independent algorithms, such as metadata loading, coordinates, LOD/refinement, patch selection, and texture layer parsing.

Validation adds SDK/unit tests plus viewer smoke and interaction baselines.

### Phase 5: CMake Builder CLI Applications and First Service Runtime Smoke

Migrate terrain and texture builder tools after the libraries they use have CMake targets. Validate by rebuilding the 1k dataset, then running viewer verification against the rebuilt output.

Current checkpoints: `build/verify_builder_cli_smoke.sh` runs the qmake and CMake `vic_geo_raster_quadtree_builder` and `vic_cbdam_mpi_builder` binaries with no arguments, verifies their current exit codes and argument-error log markers, and then runs qmake/CMake `vic_geo_raster_quadtree_builder --create` into temporary output directories under `viewer_verify_output/builders/`. The generated `victms.xml` files must both contain the expected SRS/MIME markers and match exactly. `build/verify_builder_1k_rebuild.sh` then rebuilds the 1k terrain and texture dataset into ignored qmake/CMake output directories, compares generated metadata, and verifies matching terrain artifact sizes. `build/verify_builder_1k_rebuild_viewer_smoke.sh` extends that check by running qmake and CMake viewer smoke directly against the rebuilt terrain and texture outputs. This proves both build paths can launch the CLI tools, reach the same argument parsing branch, generate equivalent 1k builder outputs, and feed those outputs back into the current viewer business path.

Service modules may first receive CMake shadow targets in this phase when their library dependencies are already covered. For `mod_victms`, the current checkpoint also runs a minimal Apache runtime smoke through `build/verify_service_victms_cmake_smoke.sh`. This validates that the CMake-built module can load in the Docker image and serve root/service/tilemap metadata from a temporary config, but it still does not replace full `deploy/server` packaging or `mod_vicrepo` parity.

### Phase 6: CMake Qt Viewer Applications

Migrate UI applications such as `vic_cbdam_viewer` and `nav3d` after the rendering/core libraries have stable CMake targets. Qt remains acceptable here because these are UI/rendering tools.

`build/verify_nav3d_1k_smoke.sh` is the canonical nav3d startup/data-load smoke gate. It accepts `NAV3D_BIN` for qmake/CMake comparison, gives each container an isolated `GEORATMAN_DIR`, seeds that directory from `testdata/nav3d/1k/georatman/`, and uses a host-side lock so concurrent qmake/CMake smoke invocations are serialized instead of fighting over runtime resources. The required markers are terrain root load, texture tilemap parsing, and `TMS BASE`; the render-loop marker is recorded when present but is not a hard smoke requirement because it is affected by the legacy GUI progress/window event path.

Validation:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

The wrapper runs the current full migration gate: CMake build, qmake build, artifact parity, staged CMake install parity, CMake `mod_victms` service runtime smoke, qmake/CMake builder CLI smoke, qmake/CMake 1k builder rebuild, qmake/CMake viewer smoke against rebuilt builder outputs, qmake/CMake viewer smoke against the original 1k dataset, qmake/CMake nav3d smoke, and qmake/CMake viewer interaction baseline. For targeted iteration, individual steps can be disabled:

```bash
RUN_CMAKE_BUILD=0 RUN_QMAKE_BUILD=0 RUN_VIEWER_INTERACTION=0 \
  bash build/verify_cmake_migration.sh
```

Equivalent individual commands are:

```bash
bash build/build_cmake.sh
bash build/check_cmake_artifacts.sh
bash build/check_cmake_install_artifacts.sh
bash build/verify_service_victms_cmake_smoke.sh
bash build/verify_builder_cli_smoke.sh
bash build/verify_builder_1k_rebuild.sh
bash build/verify_builder_1k_rebuild_viewer_smoke.sh
VIEWER_TIMEOUT_SECONDS=25 bash build/verify_viewer_1k_smoke.sh
VIEWER_BIN=/wksp/workspace_old/build/cmake/vic_cbdam_viewer \
  VIEWER_TIMEOUT_SECONDS=25 \
  LOG_FILE=viewer_1k_cmake_smoke.log \
  CONTAINER_NAME=vic_cbdam_viewer_1k_cmake_smoke \
  bash build/verify_viewer_1k_smoke.sh
NAV3D_TIMEOUT_SECONDS=45 bash build/verify_nav3d_1k_smoke.sh
NAV3D_BIN=/wksp/workspace_old/build/cmake/vic_ratman_nav3d \
  NAV3D_TIMEOUT_SECONDS=45 \
  LOG_FILE=viewer_verify_output/nav3d/nav3d_1k_cmake_smoke.log \
  CONTAINER_NAME=vic_ratman_nav3d_1k_cmake_smoke \
  bash build/verify_nav3d_1k_smoke.sh
VIEWER_TIMEOUT_SECONDS=80 bash build/verify_viewer_1k_interaction.sh
VIEWER_BIN=/wksp/workspace_old/build/cmake/vic_cbdam_viewer \
  VIEWER_TIMEOUT_SECONDS=80 \
  OUTPUT_DIR=$PWD/viewer_verify_output/1k_cmake \
  bash build/verify_viewer_1k_interaction.sh
bash build/verify_viewer_1k.sh
```

### Phase 7: Service Deployment Parity and Apache Module Runtime Validation

Migrate service deployment after core libraries, builders, and build-only service module targets are stable. Keep deployment scripts and service verification unchanged until CMake install output is proven equivalent.

Initial implementation checkpoint:

- `cmake/RatmanServiceTargets.cmake` adds the first additive service/module target, `vic_service_mod_victms`, which builds `apache_mod_victms/mod_victms.cpp` as `mod_victms.so`.
- The target links existing CMake `vic_base_xml` and `vic_core_geo_base` libraries instead of using the legacy Makefile's copied standalone source layout.
- `build/check_cmake_artifacts.sh` treats `mod_victms.so` as a CMake-only shadow module artifact. It verifies that the module builds, but does not claim qmake install parity because the legacy module is not part of the qmake install tree.
- `build/verify_service_victms_cmake_smoke.sh` loads the CMake-built `mod_victms.so` into Apache inside `qt-dev-env` and verifies root, service, and TileMap metadata endpoints from a temporary config.

Current minimal runtime validation:

```bash
cd terra-sdk-web
bash build/verify_service_victms_cmake_smoke.sh
```

Full service deployment parity remains future work and should continue to use the existing deployment verifier once the deploy image/config path is migrated:

```bash
cd terra-sdk-web
bash deploy/verify_server.sh localhost 8080
```

Before full service deployment parity exists, the required regression is:

```bash
cd terra-sdk-web
bash build/build_cmake.sh
bash build/validate_cmake_artifacts_manifest.sh
bash build/check_cmake_artifacts.sh
bash build/check_cmake_install_artifacts.sh
bash build/verify_service_victms_cmake_smoke.sh
bash build/build.sh
```

### Phase 8: Retire qmakeconfig and qmake Projects

Only remove qmakeconfig after every active target has a CMake equivalent, qmake and CMake outputs have been compared, and release packaging no longer depends on qmake metadata.

## Public CMake Conventions

- Target names use repository and module prefixes, for example `vic_base_math`, `vic_core_ratman`, `vic_core_cbdam_base`, `vic_app_cbdam_viewer`.
- Shared helper modules live under `terra-sdk-web/cmake/` until a final repository layout is approved.
- Build output stays under `terra-sdk-web/workspace_old/build/cmake`.
- Install layout is configured to match terra-sdk-web/workspace_old/output. The additive gate checks both build-tree artifacts and a staged CMake install under viewer_verify_output/cmake_install_stage without replacing qmake-installed output.
- CMake must support configuration inside the existing Docker image before any dependency is considered mandatory.
- `build/build_cmake.sh` is the canonical migration entry while the Docker image keeps its current CMake version.

## Regression Matrix

| Change type | Required validation |
| --- | --- |
| Documentation only | `git diff --check`; run the narrow referenced command if the doc changes a command, path, or required marker |
| CMake helper only | `bash build/build_cmake.sh`, `git diff --check` |
| qmakeconfig-equivalent option | `bash build/build_cmake.sh`, `bash build/build.sh`, `bash build/check_cmake_artifacts.sh` |
| spacelib foundation changes | `bash build/build_cmake.sh`, `bash build/check_cmake_artifacts.sh`, `cd ../spacelib && git status --short` |
| Additive base library target | `bash build/build_cmake.sh`, matching `ctest -R terra_sdk_base_.*_smoke`, `bash build/build.sh`, `bash build/check_cmake_artifacts.sh` |
| Additive core/CBDAM/Geo library target | `bash build/build_cmake.sh`, matching SDK/unit smoke test, `bash build/build.sh`, `bash build/check_cmake_artifacts.sh` |
| SDK smoke test change | `bash build/build_cmake.sh`; before commit run `bash build/verify_cmake_migration.sh` and refresh `viewer_verify_output/cmake_migration_gate_latest.log` |
| Terrain/texture builder | Builder CLI smoke, 1k builder rebuild, viewer smoke against rebuilt output; for viewer-facing data-path changes also run interaction against rebuilt output |
| Viewer/nav3d UI | CMake build, artifact parity, qmake viewer smoke, CMake viewer smoke with `VIEWER_BIN`, viewer interaction, manual GUI check |
| Build-only service module | `bash build/build_cmake.sh`, `bash build/validate_cmake_artifacts_manifest.sh`, `bash build/check_cmake_artifacts.sh` |
| Service deployment parity | Full build, service deploy/verify script |

For commits that change CMake targets, target dependencies, artifact manifests, SDK smoke tests, viewer/nav3d verification, or service module outputs, the final review evidence should be the full gate:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh > viewer_verify_output/cmake_migration_gate_latest.log 2>&1
```

## Risks and Controls

- Dependency drift: keep Docker as the fixed dependency source and make new CMake dependency checks report missing optional packages before requiring them.
- qmake/CMake flag mismatch: document every mirrored flag and compare build output after each target migration.
- Qt leakage into SDK libraries: first build equivalent targets, then remove Qt from non-UI libraries behind focused tests.
- GPU/rendering variation: rely on the established viewer smoke and interaction baseline instead of pixel-perfect screenshots.
- Large structural churn: defer directory moves and repository reshaping until build-system parity is complete.

## Deliverables

- `terra-sdk-web/docs/CMAKE_MIGRATION_PLAN.md`
- `terra-sdk-web/docs/QMAKECONFIG_CMAKE_MAPPING.md`
- `terra-sdk-web/docs/RATMAN_BASE_SDK_READINESS.md`
- `terra-sdk-web/CMakeLists.txt`
- `terra-sdk-web/cmake/*.cmake`
- `terra-sdk-web/cmake/RatmanSdkSmokeTests.cmake`
- `terra-sdk-web/build/build_cmake.sh`
- `terra-sdk-web/build/cmake_artifacts.tsv`
- `terra-sdk-web/build/validate_cmake_artifacts_manifest.sh`
- `terra-sdk-web/build/check_cmake_artifacts.sh`
- terra-sdk-web/build/check_cmake_install_artifacts.sh
- `terra-sdk-web/build/verify_builder_cli_smoke.sh`
- `terra-sdk-web/build/verify_builder_1k_rebuild.sh`
- `terra-sdk-web/build/verify_builder_1k_rebuild_viewer_smoke.sh`
- `terra-sdk-web/build/verify_cmake_migration.sh`
- `terra-sdk-web/build/verify_nav3d_1k_smoke.sh`
- `terra-sdk-web/tests/base/sdk_base_math_xml_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_cbdam_repository_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_geo_tilemap_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_geo_victms_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_geo_srs_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_geo_builder_smoke.cpp`
- `terra-sdk-web/tests/core/sdk_vfs_repository_smoke.cpp`
- `terra-sdk-web/testdata/nav3d/1k/local_1k.xml`
- `terra-sdk-web/testdata/nav3d/1k/georatman/config.xml`
- `terra-sdk-web/workspace_old/build/cmake/mod_victms.so`
- `spacelib/sl` build output under `terra-sdk-web/workspace_old/build/sl`
- Per-phase CMake targets and validation records in later commits
