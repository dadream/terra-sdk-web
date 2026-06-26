# Build System

## Overview

The current workspace uses Docker as the reproducible build environment and keeps the legacy qmake build as the authoritative production path. The CMake migration is additive: it builds shadow targets for comparison without removing qmake projects, qmakeconfig files, or the current source layout.

Build order:

```text
spacelib/sl
  -> ratman/base
  -> ratman core libraries
  -> CBDAM / Geo / VFS / texture and terrain modules
  -> builders, services, viewer, nav3d
```

## Docker Environment

All builds should run in the `qt-dev-env` Docker image. The image fixes the system dependency set used by the legacy code, including Qt 5, OpenMPI, GDAL, GLEW, Berkeley DB, libcurl, PROJ, Apache/APXS headers, and standard compiler tooling.

`terra-sdk-web/workspace_old/` is mounted into the container as `/wksp`.

## Legacy QMake Build

The qmake build remains the source of truth until the CMake path has full target parity and release packaging no longer depends on qmake metadata.

Common commands from `terra-sdk-web/`:

```bash
bash build/build.sh
VIEWER_TIMEOUT_SECONDS=25 bash build/verify_viewer_1k_smoke.sh
bash build/verify_viewer_1k.sh
```

Important behavior:

- `build/build.sh` runs the full legacy Docker build.
- qmake writes installed artifacts to `workspace_old/output/`.
- qmakeconfig files under `workspace_old/output/share/vic/` are still used by downstream legacy projects.
- The build scripts preserve legacy library layout quirks, including `lib/` and `lib64/` usage.

## Additive CMake Build

The migration CMake entry lives in `terra-sdk-web/CMakeLists.txt` with helper modules under `terra-sdk-web/cmake/`.

Common commands from `terra-sdk-web/`:

```bash
bash build/build_cmake.sh
bash build/validate_cmake_artifacts_manifest.sh
bash build/check_cmake_artifacts.sh
bash build/verify_builder_cli_smoke.sh
bash build/verify_builder_1k_rebuild.sh
bash build/verify_builder_1k_rebuild_viewer_smoke.sh
bash build/verify_cmake_migration.sh
```

What these commands do:

- `build/build_cmake.sh` builds `spacelib/sl` first, then configures and builds the additive Ratman/CBDAM CMake targets inside `qt-dev-env`. It also runs the CMake-only SDK smoke targets for `vic_base_math`, `vic_base_xml`, `vic_base_img` image storage/quadtree processing, `vic_base_curlstream` URL/local stream behavior, `vic_base_qxml` Qt XML database behavior, `vic_base_fetcher` lifecycle/text decode behavior, `vic_base_persistent` Berkeley DB-backed map behavior, `vic_base_mpi` single-process runtime behavior, `vic_base_gl` font metric behavior, `vic_core_geo_base` tilemap profile defaults, descriptions, and validation, VICTMS tile naming and TMS root/service/TileMap resource parsing, `vic_core_geo_srs` spatial reference parsing/unit/coordinate transformation behavior, `vic_core_geo_builder` path/tile/transform utility behavior, `vic_core_vfs` repository/local access behavior, `vic_core_cbdam_base` grid diamond, triangulation, `reference_counted_cache`, `diamond_operator`, `color_rgb`, wavelet roundtrip, `grid_diamond_state`, `delta_codec`, `null_compressor`, `diamond_vertices`, `priority_diamond`, coordinate transform, repository metadata, `raw_image` storage/sampling, and `byte_array_accessor` layout checks, `vic_core_cbdam_geo` external sampler and mosaic empty/overlap priority behavior, and `vic_core_ratman` string utility and camera-oriented position behavior, confirms the expected CTest registrations exist by exact name, then runs the same smoke tests through CTest.
- `build/validate_cmake_artifacts_manifest.sh` checks the machine-readable artifact manifest format.
- `build/check_cmake_artifacts.sh` compares CMake archives and executables under `workspace_old/build/cmake/` with qmake-installed artifacts under `workspace_old/output/`.
- `build/verify_builder_cli_smoke.sh` runs qmake and CMake builder binaries with no arguments, checks current argument-handling exit codes and log markers, then verifies `vic_geo_raster_quadtree_builder --create` generates matching `victms.xml` output.
- `build/verify_builder_1k_rebuild.sh` rebuilds the 1k terrain and texture dataset into ignored output directories with qmake and CMake builders, then compares generated metadata and terrain artifact sizes.
- `build/verify_builder_1k_rebuild_viewer_smoke.sh` rebuilds the 1k dataset, then runs qmake and CMake `vic_cbdam_viewer` smoke checks directly against those rebuilt terrain and texture outputs.
- `build/verify_cmake_migration.sh` runs the dual-build regression gate.

The CMake build configures `CMAKE_INSTALL_PREFIX=/wksp/output` so install layout can match qmake later, but the current migration checks CMake build-tree artifacts. It does not replace the qmake-installed output.

## Artifact Manifest

Artifact parity is driven by:

```text
build/cmake_artifacts.tsv
```

CMake also writes the helper-generated artifact registry during configure:

```text
workspace_old/build/cmake/terra_sdk_cmake_artifacts.tsv
```

`build/check_cmake_artifacts.sh` validates the generated registry format, rejects duplicate generated artifact rows, and requires the generated registry and the hand-authored manifest to match for every additive CMake `lib`, `bin`, and `module` artifact. The external `sl` entry remains manifest-only because it is built by the separate `spacelib` CMake step.

Columns:

```text
kind    artifact    legacy    mode
```

Supported values:

- `kind`: `sl`, `lib`, `bin`, or `module`.
- `legacy`: `qmake` for parity checks, or `cmake-only` for shadow artifacts that are not installed by qmake.
- `mode`: `file` or `executable`.

Every new additive CMake target should be added to this manifest before it is considered covered by the migration gate.

## Output Layout

Legacy qmake install output:

```text
workspace_old/output/
  bin/
  lib/
  lib64/
  include/
  share/
```

Additive CMake build output:

```text
workspace_old/build/
  sl/
  cmake/
```

Key CMake artifacts currently checked include:

- `libsl.a`
- `libvic_math.a`
- `libvic_xml.a`
- `libvic_img.a`
- `libvic_curlstream.a`
- `libvic_fetcher.a`
- `libvic_qxml.a`
- `libvic_mpi.a`
- `libvic_gl.a`
- `libvic_persistent.a`
- `libvic_vfs.a`
- `libvic_geo_base.a`
- `libvic_geo_srs.a`
- `libvic_geo_builder.a`
- `libvic_cbdam_geo.a`
- `libvic_cbdam_base.a`
- `libvic_ratman.a`
- `vic_geo_raster_quadtree_builder`
- `vic_cbdam_mpi_builder`
- `vic_cbdam_viewer`
- `vic_ratman_nav3d`
- `mod_victms.so` as a CMake-only shadow module

## Verification Gates

Fast qmake viewer smoke:

```bash
VIEWER_TIMEOUT_SECONDS=25 bash build/verify_viewer_1k_smoke.sh
```

Viewer interaction baseline:

```bash
VIEWER_TIMEOUT_SECONDS=80 bash build/verify_viewer_1k_interaction.sh
```

Nav3D startup/data-load smoke:

```bash
NAV3D_TIMEOUT_SECONDS=45 bash build/verify_nav3d_1k_smoke.sh
```

Full CMake migration gate:

```bash
bash build/verify_cmake_migration.sh
```

The full gate runs CMake build, qmake build, artifact parity, qmake/CMake builder CLI smoke, qmake/CMake 1k builder rebuild, qmake/CMake viewer smoke on rebuilt builder outputs, qmake/CMake viewer smoke on the original 1k dataset, qmake/CMake nav3d smoke, and qmake/CMake viewer interaction checks.

## Known Boundaries

- qmake and qmakeconfig are not removed yet.
- CMake targets mirror the current source layout and dependencies.
- Some non-final core targets still depend on Qt/OpenGL because the current code does.
- `mod_victms.so` is currently build-only in CMake and does not prove Apache deployment parity.
- Additional SDK-level algorithm tests are future work after the build-system baseline is stable.

## Related Documents

- `docs/CMAKE_MIGRATION_PLAN.md`
- `docs/CMAKE_MIGRATION_STATUS.md`
- `docs/CMAKE_MIGRATION_VERIFICATION.md`
- `docs/viewer_baseline/USAGE.md`
