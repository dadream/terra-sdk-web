# CMake Migration Status

## Current Checkpoint

Status date: 2026-06-29.

The current checkpoint implements the first additive CMake migration slice while keeping the Docker environment and qmake build path intact. It is a validated vertical slice, not the final removal of qmake or qmakeconfig.

Implemented:

- Top-level migration CMake entry at `terra-sdk-web/CMakeLists.txt`.
- CMake helper modules under `terra-sdk-web/cmake/` for compiler options, dependency discovery, install layout, target helpers, Ratman base targets, Ratman core targets, and app targets.
- APXS/Apache header discovery and a CMake module helper are present for service/module migration.
- First Apache module shadow target: `vic_service_mod_victms`, producing `workspace_old/build/cmake/mod_victms.so`.
- CMake `mod_victms` runtime smoke verification: `build/verify_service_victms_cmake_smoke.sh`, which loads the CMake-built module into Apache inside `qt-dev-env` and verifies root, service, and TileMap metadata endpoints.
- Docker CMake build entry: `build/build_cmake.sh`.
- Machine-readable artifact manifest: `build/cmake_artifacts.tsv`.
- Helper-generated CMake artifact registry: `workspace_old/build/cmake/terra_sdk_cmake_artifacts.tsv`.
- Standalone artifact manifest validator: `build/validate_cmake_artifacts_manifest.sh`.
- CMake/qmake artifact parity check: `build/check_cmake_artifacts.sh`, including manifest-to-registry drift detection for helper-generated artifacts.
- Staged CMake install artifact parity check: build/check_cmake_install_artifacts.sh runs cmake --install into viewer_verify_output/cmake_install_stage/ and verifies install-tree artifact names, locations, and executable bits without overwriting qmake output.
- Builder CLI smoke verification: `build/verify_builder_cli_smoke.sh`, covering qmake/CMake no-argument startup and argument-error markers for `vic_geo_raster_quadtree_builder` and `vic_cbdam_mpi_builder`, plus qmake/CMake `vic_geo_raster_quadtree_builder --create` `victms.xml` output parity.
- Builder 1k rebuild verification: `build/verify_builder_1k_rebuild.sh`, covering qmake/CMake rebuild of 1k terrain and texture outputs into ignored per-run directories, metadata comparison, and terrain artifact size parity.
- Builder rebuild viewer smoke verification: `build/verify_builder_1k_rebuild_viewer_smoke.sh`, covering qmake/CMake viewer loading of freshly rebuilt qmake/CMake 1k terrain and texture outputs.
- Dual-build migration gate: `build/verify_cmake_migration.sh`.
- Nav3D 1k smoke verification: `build/verify_nav3d_1k_smoke.sh`.
- Nav3D smoke runtime template: `testdata/nav3d/1k/georatman/config.xml`.
- CMake-aware viewer verification through `VIEWER_BIN`, with optional `VIEWER_ELEVATION_PATH` and `VIEWER_TEXTURE_PATH` overrides for rebuilt dataset outputs.
- Exact-name CTest registration checks in `build/build_cmake.sh` for the sixteen current SDK smoke tests.
- Verification-only viewer window sizing in `ratman/apps/cbdam/viewer/`, including a GL framebuffer size guard before scripted actions.
- qmakeconfig-to-CMake responsibility map: `docs/QMAKECONFIG_CMAKE_MAPPING.md`.
- Ratman base SDK-readiness audit: `docs/RATMAN_BASE_SDK_READINESS.md`.
- CMake-only SDK smoke tests: `terra_sdk_base_math_xml_smoke` for high-readiness base math/XML behavior, including scalar functor solver lifecycle, bounded scatter search and differential evolution minimizer behavior, Nelder-Mead minimizer header/single-step behavior, XML traversal, typed/default/vector attribute conversion, and parse-error reporting, `terra_sdk_base_img_smoke` for selected `vic_base_img` image storage and quadtree processing behavior, `terra_sdk_base_curlstream_smoke` for URL parsing and local stream adapter behavior, `terra_sdk_base_qxml_smoke` for Qt XML database adapter behavior, `terra_sdk_base_fetcher_smoke` for fetcher lifecycle and text decode behavior, `terra_sdk_base_persistent_smoke` for Berkeley DB-backed persistent map behavior, `terra_sdk_base_mpi_smoke` for single-process MPI initialization/runtime metadata, `terra_sdk_base_gl_smoke` for GL font metric behavior without creating a GL context, `terra_sdk_geo_tilemap_smoke` for platform-neutral Geo/TMS tilemap profile defaults, descriptions, and validation, `terra_sdk_geo_victms_smoke` for VICTMS tile naming, TileMap description round-tripping, and TMS root/service/TileMap resource parsing, `terra_sdk_geo_srs_smoke` for Geo SRS parsing, unit reporting, copy/reset behavior, and WGS84 coordinate transformations, `terra_sdk_geo_builder_smoke` for Geo builder path cleanup, quadtree naming, output driver selection, color remap identity, and identity reprojection behavior, `terra_sdk_vfs_repository_smoke` for VFS repository round-tripping and local file/repository access, `terra_sdk_cbdam_repository_smoke` for CBDAM grid diamond topology, simple polygon triangulation, `reference_counted_cache` lifecycle, `diamond_operator` rounding helpers and wavelet roundtrip, `color_rgb` arithmetic, `grid_diamond_state` flags/serialization, `delta_codec` root patch distribution, `null_compressor` patch serialization, `diamond_vertices` patch ray intersection, `ray` primitive intersections, `priority_diamond` refinement/coarsening ordering, coordinate transforms, repository metadata round-tripping, `raw_image` tiled storage/sampling, and `byte_array_accessor` patch payload layout, and `terra_sdk_cbdam_geo_smoke` for CBDAM Geo external sampler and mosaic empty/overlap priority behavior. All are built and run by `terra_sdk_cmake_smoke` and registered with CTest.

- `terra_sdk_ratman_core_smoke` links against `vic_core_ratman` and validates string utility behavior plus planar camera-oriented position math without opening a window or GL context.

## Validation Evidence

Full gate command:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

Latest full gate log from the current checkpoint:

```text
terra-sdk-web/viewer_verify_output/cmake_migration_gate_latest.log
```

This log must be refreshed after any change to CMake targets, SDK smoke tests, artifact manifests, viewer/nav3d verification, or service module outputs. The current SDK smoke set includes the base smoke tests, Geo tilemap/VICTMS/SRS/builder checks, VFS repository/local access checks, CBDAM repository behavior checks, and Ratman core utility/camera checks listed above.

The current gate also includes builder CLI smoke checks, a 1k builder rebuild check, and viewer smoke against the rebuilt qmake/CMake builder outputs. They freeze current no-argument argument-handling behavior for qmake and CMake builder binaries, verify the lightweight Geo quadtree create output, compare qmake/CMake regenerated 1k metadata and terrain artifact sizes, and prove those regenerated outputs can be consumed by `vic_cbdam_viewer`.

This log was produced by redirecting the full gate output as described in `docs/CMAKE_MIGRATION_VERIFICATION.md`. The reusable review command in that document still uses `cmake_migration_gate_full.log`; either name is acceptable when the log contains the required pass markers.

Required pass markers from the latest run:

```text
Artifact manifest validation passed: 22 artifact row(s).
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
OK cmake-only mod_victms.so
CMake/qmake artifact parity check passed.
Staged CMake install artifact parity check passed.
CMake mod_victms service smoke passed.
Builder CLI smoke passed: qmake and CMake builder argument handling and create output matched.
1k builder rebuild verification passed.
Builder rebuild viewer smoke passed: qmake and CMake viewer loaded rebuilt outputs.
Smoke check passed: nav3d loaded terrain/texture.
CMake migration verification gate passed.
```

The latest run also produced passing qmake and CMake viewer interaction summaries with `1280x720` captures under `viewer_verify_output/1k/` and `viewer_verify_output/1k_cmake/`. Both summaries reported zero failed checks, and the qmake/CMake viewer and nav3d exit files contained `0`.

The latest full gate log should contain all SDK smoke pass markers and the CTest summary for `terra_sdk_base_math_xml_smoke`, `terra_sdk_base_img_smoke`, `terra_sdk_base_curlstream_smoke`, `terra_sdk_base_qxml_smoke`, `terra_sdk_base_fetcher_smoke`, `terra_sdk_base_persistent_smoke`, `terra_sdk_base_mpi_smoke`, `terra_sdk_base_gl_smoke`, `terra_sdk_geo_tilemap_smoke`, `terra_sdk_geo_victms_smoke`, `terra_sdk_geo_srs_smoke`, `terra_sdk_geo_builder_smoke`, `terra_sdk_vfs_repository_smoke`, `terra_sdk_cbdam_repository_smoke`, `terra_sdk_cbdam_geo_smoke`, and `terra_sdk_ratman_core_smoke`, proving these SDK smoke tests are part of the migration gate and discoverable through the standard CTest entry.

The gate currently covers:

- CMake build.
- qmake build.
- Manifest validation and CMake/qmake library and executable artifact parity from `build/cmake_artifacts.tsv`.
- Staged CMake install artifact parity from build/cmake_artifacts.tsv, installed into ignored verification output rather than workspace_old/output.
- CMake `mod_victms` Apache runtime smoke from the CMake-built module.
- qmake and CMake builder CLI smoke checks.
- qmake and CMake 1k builder rebuild checks.
- qmake and CMake viewer smoke checks against rebuilt builder outputs.
- qmake and CMake `vic_cbdam_viewer` smoke checks.
- qmake and CMake `vic_ratman_nav3d` startup/data-load smoke checks.
- qmake and CMake viewer interaction baseline checks.

## Known Boundaries

- qmake remains the authoritative legacy build path.
- CMake targets are additive and mirror the current layout; source directory moves are intentionally deferred.
- qmakeconfig is not removed yet.
- Qt/OpenGL dependencies still exist in some non-final core targets where the current code requires them.
- Service and Apache module CMake migration is not complete; `mod_victms.so` has build and minimal Apache runtime smoke coverage, but full `deploy/server` packaging, `mod_vicrepo` parity, tile image serving, and release deployment remain future work.
- SDK-level algorithm tests beyond base math/XML, selected `vic_base_img` image behavior, `vic_base_curlstream` URL/local stream behavior, `vic_base_qxml` database adapter behavior, `vic_base_fetcher` lifecycle/text decode behavior, `vic_base_persistent` map behavior, `vic_base_mpi` single-process runtime behavior, `vic_base_gl` font metrics, additional Geo tilemap/service metadata edge cases, VICTMS/TMS resource parsing, CBDAM grid diamond topology/state, simple polygon triangulation, `reference_counted_cache` lifecycle, `diamond_operator` rounding helpers and wavelet roundtrip, `color_rgb` arithmetic, `delta_codec` root distribution, `null_compressor` patch serialization, `diamond_vertices` patch ray intersection, `ray` primitive intersections, `priority_diamond` ordering, coordinate transforms, repository metadata, `raw_image` storage/sampling, `byte_array_accessor` layout, CBDAM Geo sampler behavior, and Ratman core string/camera behavior are still future work after the build-system baseline is stable.

## Next Steps

1. Keep expanding SDK-level tests for platform-independent Geo/CBDAM behavior in dependency order before removing Qt from core libraries.
2. Continue reducing qmakeconfig responsibilities only through CMake modules and validated target parity.
3. Add service deployment parity only after core, builder, viewer, and nav3d parity remains stable.
4. Refresh `viewer_verify_output/cmake_migration_gate_latest.log` with the full gate before each CMake migration review.

## Related Documents

- `docs/CMAKE_MIGRATION_PLAN.md`
- `docs/CMAKE_MIGRATION_VERIFICATION.md`
- `docs/viewer_baseline/USAGE.md`
