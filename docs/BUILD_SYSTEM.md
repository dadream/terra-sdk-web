# Build System

## Overview

Build ownership is now split across two adjacent repositories:

- `terra-sdk/` owns SL, Ratman/CBDAM sources, the root CMake target graph,
  and SDK smoke tests.
- `terra-sdk-web/` owns the `qt-dev-env` Docker workflow, datasets,
  artifact manifests, and end-to-end verification.
- qmake remains available as the legacy comparison path until its retirement
  criteria are met.

The dependency order is:

```text
spacelib/sl
  -> ratman/base
  -> Geo / VFS / CBDAM
  -> Ratman
  -> builders / services / viewer / nav3d
```

Both build paths require at least C++14. CMake disables compiler extensions.

## Docker Environment

Run canonical builds from `terra-sdk-web/`. The `qt-dev-env` image fixes
Qt 5, OpenMPI, GDAL, GLEW, Berkeley DB, libcurl, PROJ, Apache/APXS, and the
compiler toolchain.

`workspace_old/` is mounted as `/wksp`; the adjacent monorepo is mounted
at `/wksp/src/terra-sdk`. Override its host location
with `TERRA_SDK_REPO_DIR` when the repositories are not siblings.

## CMake Build

The active CMake entry is `../terra-sdk/CMakeLists.txt`, with helper modules
under `../terra-sdk/cmake/` and tests under `../terra-sdk/tests/`.

```bash
bash build/build_cmake.sh
```

This command configures one integrated build tree at
`workspace_old/build/cmake/`, builds SL in-tree, builds all manifest-listed
libraries/apps/services, verifies all 16 exact CTest registrations, runs CTest,
and fails if the compiler log contains `warning:`.

Useful checks:

```bash
bash build/validate_cmake_artifacts_manifest.sh
bash build/check_cmake_artifacts.sh
bash build/check_cmake_install_artifacts.sh
bash build/verify_service_victms_cmake_smoke.sh
```

The staged install check writes under
`viewer_verify_output/cmake_install_stage/`; it never replaces qmake output.

## Legacy QMake Build

```bash
bash build/build.sh
```

The wrapper mounts `../terra-sdk/spacelib` and `../terra-sdk/ratman` into
their legacy container paths, then installs to `workspace_old/output/`.
It retains qmakeconfig and current artifact layout while enforcing C++14 and a
zero-warning compiler-log gate.

## Artifact Contract

`build/cmake_artifacts.tsv` is the hand-reviewed contract. CMake writes the
generated registry to:

```text
workspace_old/build/cmake/terra_sdk_cmake_artifacts.tsv
```

The parity checks cover 22 rows, including integrated
`workspace_old/build/cmake/spacelib/src/sl/libsl.a`, Ratman libraries,
builders, viewer, nav3d, and `mod_victms.so`. For qmake rows, checks compare
names and modes against qmake output; CMake-only rows are validated in the
build and staged-install trees.

## Regression Gate

Run before committing build, source-layout, SDK, viewer, builder, or service
changes:

```bash
bash build/verify_cmake_migration.sh
```

The gate covers both builds, zero warnings, 16 SDK tests, artifact and install
parity, builder CLI and 1k rebuild checks, Apache service smoke, viewer smoke
and interaction baselines, and qmake/CMake nav3d startup/data-load smoke.

Focused viewer commands remain:

```bash
VIEWER_TIMEOUT_SECONDS=25 bash build/verify_viewer_1k_smoke.sh
VIEWER_TIMEOUT_SECONDS=80 bash build/verify_viewer_1k_interaction.sh
NAV3D_TIMEOUT_SECONDS=45 bash build/verify_nav3d_1k_smoke.sh
```

## Known Boundaries

- qmake and qmakeconfig are retained for compatibility and parity checks.
- CMake source lists are still centralized in `terra-sdk/cmake/`.
- Some current core targets still carry Qt/OpenGL/platform dependencies.
- Release packaging and downstream consumer exports are not complete.
- Physical source moves are deferred until component-level CMake ownership is
  established.

See `../terra-sdk/docs/MONOREPO_MIGRATION.md` for the remaining monorepo
phases and `docs/CMAKE_MIGRATION_VERIFICATION.md` for evidence details.
