# qmakeconfig to CMake Mapping

## Purpose

This document records how the legacy Ratman `qmakeconfig` repository responsibilities are being replaced by additive CMake files. It is a Phase 1 review aid: qmakeconfig remains in place until every active target has CMake coverage and validation evidence.

Current CMake paths in this document are rooted in the adjacent `terra-sdk/` monorepo; `terra-sdk-web` retains only Docker orchestration and verification.

## Scope

Covered here:

- default compiler, feature, and output layout settings;
- dependency discovery for libraries used by the current CMake migration slice;
- reusable library, executable, and module target helpers;
- artifact parity checks for CMake build-tree outputs and staged CMake install outputs against qmake-installed outputs;
- targeted runtime smoke for the current CMake service module.

Not covered yet:

- removing `ratman/qmakeconfig`;
- replacing every historical optional `xvic_*.pri` dependency;
- moving source directories or changing public include paths;
- removing Qt/OpenGL from non-UI code.

## Responsibility Map

| qmakeconfig source | Legacy responsibility | CMake replacement | Status |
| --- | --- | --- | --- |
| `default/default_pre.pri` | default CONFIG, thread/staticlib defaults, lib32/lib64 selection, PREFIX-derived install paths | `cmake/CompilerOptions.cmake`, `cmake/InstallLayout.cmake` | covered for current Docker/Linux build |
| `default/default_post.pri` | Debug/Release selection, target suffixes, output dirs, large-file macros, release optimization flags | `cmake/CompilerOptions.cmake`, target properties in helper modules | covered except qmake target suffix compatibility is not used by current Release gate |
| `xvic/xvic_sl.pri` | SL include/library lookup and legacy ISO C feature macros | in-tree `sl` plus `terra_sdk_sl`; CMake no longer needs the ISO macros after `std::lrint` migration | covered; qmake macros remain until qmake retirement |
| `xvic/xvic_curl.pri`, `xvic_zlib.pri` | system libcurl/zlib lookup and link flags | `terra_sdk_curl`, `terra_sdk_zlib` | covered |
| `xvic_mpi.pri` | MPI include/link flags | `terra_sdk_mpi` | covered for C++ targets |
| `xvic_gdal.pri`, `xvic_shp.pri` | GDAL and Shapelib lookup | `terra_sdk_gdal`, `terra_sdk_shp` | covered |
| `xvic_db4.pri` | Berkeley DB C/C++ libraries | `terra_sdk_db4` | covered |
| `xvic_glew.pri` and OpenGL usage in projects | GLEW/OpenGL/GLU link flags | `terra_sdk_glew`, `terra_sdk_opengl`, `terra_sdk_glu` | covered for viewer/nav3d/current rendering targets |
| Qt usage through qmake projects | Qt Core, Widgets, OpenGL, XML, Network, PrintSupport | `terra_sdk_qt_*` interface targets | covered for current targets; not final SDK shape |
| qmake library/app boilerplate | source lists, include roots, install destinations, output names | `cmake/TargetHelpers.cmake` and `cmake/Ratman*Targets.cmake` | covered for manifest-listed targets and staged install layout |
| Apache module Makefile/qmake-adjacent behavior | module output naming and Apache/APR/APU headers | `terra_sdk_apxs`, `terra_sdk_add_module`, `vic_service_mod_victms` | build plus minimal Apache runtime smoke for `mod_victms` |

## Historical Optional Dependencies

The legacy `xvic.pri` aggregates many optional dependencies, including OpenCV, OpenSceneGraph, CUDA, Cg, VTK, GSL, gphoto2, DCMTK, lib3ds, LZO, and SRB stream support. These are not part of the current validated CMake slice unless an active target requires them.

Rule for adding one of these dependencies:

- identify the active target that needs it;
- add a focused CMake dependency target in `cmake/Dependencies.cmake`;
- add or update the affected CMake target;
- record the artifact in `build/cmake_artifacts.tsv` when it produces a checked output;
- run the phase-specific regression gate before claiming coverage.

## Verification

Phase 1 parity is validated by:

```bash
cd terra-sdk-web
bash build/build_cmake.sh
bash build/build.sh
bash build/validate_cmake_artifacts_manifest.sh
bash build/check_cmake_artifacts.sh
bash build/check_cmake_install_artifacts.sh
bash build/verify_service_victms_cmake_smoke.sh
```

The broader current checkpoint is validated by:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

## Retirement Criteria

`ratman/qmakeconfig` can only be removed after:

- every active qmake-built target has a CMake equivalent or is explicitly retired;
- release packaging and downstream projects no longer include qmakeconfig files;
- qmake/CMake build-tree and staged install artifact parity has been reviewed for all active outputs;
- SDK-level tests cover platform-independent core behavior;
- viewer/nav3d/service regression gates still pass from CMake-built artifacts.
