# CMake Migration Verification

## Purpose

This document defines the verification entry point for the additive qmake-to-CMake migration. It keeps the current Docker environment and qmake build path active while validating that the new CMake path can build and run the same critical viewer/nav3d checks.

The CMake source root, helper modules, and SDK smoke sources now live in the adjacent `terra-sdk/` monorepo; commands remain in this integration repository.

## Full Gate

Run the full gate before reviewing or committing CMake migration changes:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

For review evidence, capture the full gate output. Use a stable name such as `cmake_migration_gate_full.log` for submitted review evidence, or `cmake_migration_gate_latest.log` for the latest local checkpoint:

```bash
cd terra-sdk-web
mkdir -p viewer_verify_output
bash build/verify_cmake_migration.sh > viewer_verify_output/cmake_migration_gate_full.log 2>&1
tail -n 80 viewer_verify_output/cmake_migration_gate_full.log
```

The full gate runs:

- `build/build_cmake.sh`
- SDK base smoke tests: `terra_sdk_base_math_xml_smoke` for `vic_base_math` callbacks, scalar functor solver lifecycle, bounded scatter search and differential evolution minimizer behavior, and Nelder-Mead minimizer header/single-step behavior plus `vic_base_xml` traversal, typed/default/vector attribute conversion, and parse-error reporting, `terra_sdk_base_img_smoke` for selected `vic_base_img` image storage/quadtree processing behavior, `terra_sdk_base_curlstream_smoke` for URL parsing and local stream adapter behavior, `terra_sdk_base_qxml_smoke` for Qt XML database adapter behavior, `terra_sdk_base_fetcher_smoke` for fetcher lifecycle and text decode behavior, `terra_sdk_base_persistent_smoke` for Berkeley DB-backed persistent map behavior, `terra_sdk_base_mpi_smoke` for single-process MPI initialization/runtime metadata, and `terra_sdk_base_gl_smoke` for GL font metric behavior without creating a GL context
- SDK Geo smoke tests: `terra_sdk_geo_tilemap_smoke` for `vic_core_geo_base` tilemap profile defaults, descriptions, and validation, `terra_sdk_geo_victms_smoke` for VICTMS tile naming, TileMap description round-tripping, and TMS root/service/TileMap resource parsing, and `terra_sdk_geo_srs_smoke` for `vic_core_geo_srs` spatial reference parsing, unit reporting, and WGS84 coordinate transformations
- SDK Geo builder smoke test: `terra_sdk_geo_builder_smoke` for `vic_core_geo_builder` path cleanup, quadtree naming, output driver selection, color remap identity, and identity reprojection behavior
- SDK VFS smoke test: `terra_sdk_vfs_repository_smoke` for `vic_core_vfs` repository round-tripping, local file access, and local repository access
- SDK CBDAM smoke tests: `terra_sdk_cbdam_repository_smoke` for `vic_core_cbdam_base` grid diamond topology, simple polygon triangulation, `reference_counted_cache` lifecycle, `diamond_operator` rounding helpers and wavelet roundtrip, `color_rgb` arithmetic, `grid_diamond_state` flags/serialization, `delta_codec` root patch distribution, `null_compressor` patch serialization, `diamond_vertices` patch ray intersection, `ray` primitive intersections, `priority_diamond` refinement/coarsening ordering, coordinate transforms, repository metadata round-tripping, `raw_image` tiled storage/sampling, and `byte_array_accessor` patch payload layout; `terra_sdk_cbdam_geo_smoke` for `vic_core_cbdam_geo` external height/RGB samplers and mosaic empty/overlap priority behavior
- SDK Ratman core smoke test: `terra_sdk_ratman_core_smoke` for `vic_core_ratman` string utility behavior and planar camera-oriented position math without opening a window or GL context
- CTest registration for the SDK smoke tests; `build/build_cmake.sh` fails if any expected test name is not discoverable
- `build/build.sh`
- `build/check_cmake_artifacts.sh`
- build/check_cmake_install_artifacts.sh
- CMake `mod_victms` Apache runtime smoke verification through `build/verify_service_victms_cmake_smoke.sh`
- qmake/CMake builder CLI smoke verification through `build/verify_builder_cli_smoke.sh`, including no-argument handling and `vic_geo_raster_quadtree_builder --create` output parity
- qmake/CMake 1k builder rebuild verification through `build/verify_builder_1k_rebuild.sh`
- qmake/CMake viewer smoke verification against freshly rebuilt builder outputs through `build/verify_builder_1k_rebuild_viewer_smoke.sh`
- qmake `vic_cbdam_viewer` smoke verification
- CMake `vic_cbdam_viewer` smoke verification
- qmake `vic_ratman_nav3d` startup/data-load smoke verification
- CMake `vic_ratman_nav3d` startup/data-load smoke verification
- qmake viewer interaction baseline verification
- CMake viewer interaction baseline verification

The CMake configure phase should also report APXS and Apache header discovery when the Docker image provides them. The CMake build now includes the `vic_service_mod_victms` shadow target, `build/check_cmake_artifacts.sh` verifies the resulting CMake-only `mod_victms.so` artifact, and `build/verify_service_victms_cmake_smoke.sh` verifies that Apache can load the CMake-built module and serve root/service/tilemap metadata. The staged install check verifies that CMake install rules place manifest-listed artifacts under the expected output layout without writing into workspace_old/output.

Artifact checks are driven by:

```text
terra-sdk-web/build/cmake_artifacts.tsv
```

Every new additive CMake target must be added to this manifest as either `qmake` parity or `cmake-only`. During CMake configure, the target helpers also write:

```text
terra-sdk-web/workspace_old/build/cmake/terra_sdk_cmake_artifacts.tsv
```

`build/check_cmake_artifacts.sh` compares that generated registry with the hand-authored manifest, so a newly added helper-based target fails the gate if it is not registered for artifact parity. Validate the manifest format without requiring build outputs:

```bash
cd terra-sdk-web
bash build/validate_cmake_artifacts_manifest.sh
```

## Shell And Path Notes

Run the commands from a WSL/bash shell whenever possible. When launching WSL commands from PowerShell, avoid expanding `OUTPUT_DIR=$PWD/...` on the PowerShell side because Docker may receive a path like `Microsoft.PowerShell.Core/FileSystem::...`, which is not a valid bind mount. Use an explicit WSL path instead, for example:

```bash
OUTPUT_DIR=/path/to/terra-sdk-web/viewer_verify_output/1k_cmake
```

## Targeted Iteration

Use environment flags only for local iteration after a full gate has already passed:

```bash
RUN_CMAKE_BUILD=0 RUN_QMAKE_BUILD=0 bash build/verify_cmake_migration.sh
```

Common flags:

- `RUN_CMAKE_BUILD=0`: reuse the existing CMake build output.
- `RUN_QMAKE_BUILD=0`: reuse the existing qmake build output.
- `RUN_ARTIFACT_CHECK=0`: skip artifact parity checks.
- `RUN_CMAKE_INSTALL_CHECK=0`: skip staged CMake install artifact parity checks.
- `RUN_SERVICE_VICTMS_SMOKE=0`: skip the CMake `mod_victms` Apache runtime smoke check.
- `RUN_BUILDER_CLI_SMOKE=0`: skip builder CLI argument-handling and create-output smoke checks.
- `RUN_BUILDER_1K_REBUILD=0`: skip qmake/CMake 1k builder rebuild checks.
- `RUN_BUILDER_REBUILD_VIEWER_SMOKE=0`: skip viewer smoke checks against freshly rebuilt builder outputs.
- `RUN_VIEWER_SMOKE=0`: skip viewer smoke checks.
- `RUN_NAV3D_SMOKE=0`: skip nav3d smoke checks.
- `RUN_VIEWER_INTERACTION=0`: skip viewer interaction baseline checks.

Do not use skipped runs as final review evidence.

## Expected Evidence

The latest full gate should contain:

```text
Artifact manifest validation passed:
SDK smoke passed: vic_base_math and vic_base_xml
SDK smoke passed: vic_base_img gl_image and quadtree processor
SDK smoke passed: vic_base_curlstream URL and local stream
SDK smoke passed: vic_base_qxml database adapter
SDK smoke passed: vic_base_fetcher lifecycle and text decode
SDK smoke passed: vic_base_persistent map
SDK smoke passed: vic_base_mpi single-process runtime
SDK smoke passed: vic_base_gl font metrics
SDK smoke passed: vic_core_geo_base tilemap_config
SDK smoke passed: vic_core_geo_base VICTMS and TMS resources
SDK smoke passed: vic_core_geo_srs spatial_reference
SDK smoke passed: vic_core_geo_builder utility and transforms
SDK smoke passed: vic_core_vfs repository and local VFS
SDK smoke passed: vic_core_cbdam_base grid diamonds, triangulation, reference_counted_cache, diamond_operator, color_rgb, wavelet_roundtrip, grid_diamond_state, delta_codec, null_compressor, diamond_vertices, ray intersections, priority_diamond, coordinate transforms, repository_parameters, raw_image, and byte_array_accessor
SDK smoke passed: vic_core_cbdam_geo samplers and mosaic priority
SDK smoke passed: vic_core_ratman string utility and oriented position
100% tests passed, 0 tests failed out of 16
CMake artifact registry matches manifest entries.
CMake/qmake artifact parity check passed.
Staged CMake install artifact parity check passed.
OK cmake-only mod_victms.so
CMake mod_victms service smoke passed.
Builder CLI smoke passed: qmake and CMake builder argument handling and create output matched.
1k builder rebuild verification passed.
Builder rebuild viewer smoke passed: qmake and CMake viewer loaded rebuilt outputs.
Smoke check passed: nav3d loaded terrain/texture.
CMake migration verification gate passed.
Executed steps:
```

The current checkpoint log from the latest local run is:

```text
terra-sdk-web/viewer_verify_output/cmake_migration_gate_latest.log
```

Viewer interaction outputs should include separate qmake and CMake reports:

```text
terra-sdk-web/viewer_verify_output/1k/report.html
terra-sdk-web/viewer_verify_output/1k_cmake/report.html
```

Nav3D smoke outputs should include separate qmake and CMake logs plus script-status files:

```text
terra-sdk-web/viewer_verify_output/nav3d/nav3d_1k_smoke.log
terra-sdk-web/viewer_verify_output/nav3d/nav3d_1k_smoke.exit
terra-sdk-web/viewer_verify_output/nav3d/nav3d_1k_cmake_smoke.log
terra-sdk-web/viewer_verify_output/nav3d/nav3d_1k_cmake_smoke.exit
```

Service smoke outputs should include Apache logs and metadata responses:

```text
terra-sdk-web/viewer_verify_output/service_victms_cmake/apache_stdout.log
terra-sdk-web/viewer_verify_output/service_victms_cmake/apache_stderr.log
terra-sdk-web/viewer_verify_output/service_victms_cmake/root.xml
terra-sdk-web/viewer_verify_output/service_victms_cmake/service.xml
terra-sdk-web/viewer_verify_output/service_victms_cmake/tilemap.xml
```

Builder CLI smoke outputs should include qmake and CMake logs plus exit-code files:

```text
terra-sdk-web/viewer_verify_output/builders/qmake_geo_builder.log
terra-sdk-web/viewer_verify_output/builders/qmake_geo_builder.exit
terra-sdk-web/viewer_verify_output/builders/cmake_geo_builder.log
terra-sdk-web/viewer_verify_output/builders/cmake_geo_builder.exit
terra-sdk-web/viewer_verify_output/builders/qmake_cbdam_mpi_builder.log
terra-sdk-web/viewer_verify_output/builders/qmake_cbdam_mpi_builder.exit
terra-sdk-web/viewer_verify_output/builders/cmake_cbdam_mpi_builder.log
terra-sdk-web/viewer_verify_output/builders/cmake_cbdam_mpi_builder.exit
terra-sdk-web/viewer_verify_output/builders/geo_create.*/qmake_geo_builder/texture/victms.xml
terra-sdk-web/viewer_verify_output/builders/geo_create.*/cmake_geo_builder/texture/victms.xml
```

Builder `.exit` files record the tested builder binary exit codes. Viewer/nav3d `.exit` files record the smoke script result, not necessarily the long-running GUI process exit code.

Builder 1k rebuild outputs are written to ignored per-run directories:

```text
terra-sdk-web/viewer_verify_output/builders/1k_rebuild/run.*/qmake/
terra-sdk-web/viewer_verify_output/builders/1k_rebuild/run.*/cmake/
```

Builder rebuild viewer smoke writes its own rebuild and viewer smoke evidence:

```text
terra-sdk-web/viewer_verify_output/builders/1k_rebuild_for_viewer/run.*/qmake/
terra-sdk-web/viewer_verify_output/builders/1k_rebuild_for_viewer/run.*/cmake/
terra-sdk-web/viewer_verify_output/builders/1k_rebuild_viewer/viewer_qmake_rebuild_smoke.log
terra-sdk-web/viewer_verify_output/builders/1k_rebuild_viewer/viewer_cmake_rebuild_smoke.log
```

## Related Documents

- `docs/CMAKE_MIGRATION_PLAN.md`
- `docs/CMAKE_MIGRATION_STATUS.md`
- `docs/viewer_baseline/USAGE.md`
