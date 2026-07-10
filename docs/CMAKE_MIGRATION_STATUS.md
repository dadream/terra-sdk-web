# CMake Migration Status

## Current Checkpoint

Status date: 2026-07-11.

The additive CMake migration has reached the integrated monorepo checkpoint.
SL and Ratman histories are preserved under the adjacent `terra-sdk/`
repository, while Docker orchestration and end-to-end verification remain in
`terra-sdk-web/`. qmake is still retained as the legacy parity path.

Imported source baselines:

- spacelib: `357a7b8a0311bddf08eb942118a3843638aac20d`
- ratman: `865fd78deb3a8938dbddf53f4d7e0f4858c13a0d`

## Implemented

- Root CMake entry: `../terra-sdk/CMakeLists.txt`.
- CMake target/dependency modules: `../terra-sdk/cmake/`.
- Sixteen SDK smoke tests: `../terra-sdk/tests/`.
- In-tree SL target `sl` and alias `Terra::sl`; generated `config.h`
  stays in the build tree.
- C++14 minimum for CMake and qmake; CMake extensions disabled.
- Current base, Geo, VFS, CBDAM, Ratman, builder, viewer, nav3d, and
  `mod_victms` targets.
- Docker CMake entry `build/build_cmake.sh` and legacy qmake entry
  `build/build.sh`, both with zero-warning gates.
- A 22-row artifact contract covering build-tree and staged-install parity,
  including `libsl.a`.
- Builder CLI/create, 1k rebuild, rebuilt-output viewer, service, viewer
  baseline, and nav3d runtime checks.
- Deterministic nav3d atmosphere initialization, finite-state recovery, and
  bounded sky lookup, validated after an intermittent pre-render crash.

The original source layout and public `sl/...` and `vic/...` include paths
are intentionally unchanged at this checkpoint.

## Validation Evidence

Authoritative command:

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

Latest reviewed console log:

```text
terra-sdk-web/viewer_verify_output/monorepo_release_gate_final.console.log
```

Required evidence from the 2026-07-11 run:

- CMake and qmake compiler warnings: 0.
- CTest: 16/16 passed.
- Artifact manifest: 22 rows validated.
- CMake/qmake build artifact parity: passed.
- Staged CMake install parity: passed.
- `mod_victms` Apache runtime smoke: passed.
- Builder CLI/create and 1k rebuild parity: passed.
- Rebuilt-output viewer checks: passed.
- qmake/CMake viewer smoke and interaction baselines: passed.
- qmake/CMake nav3d terrain/texture load and render-loop smoke: passed.
- Final marker: `CMake migration verification gate passed.`

The atmosphere fix also passed ten consecutive qmake nav3d smoke runs and
three consecutive CMake nav3d smoke runs before the full gate.

## Known Boundaries

- qmake and qmakeconfig remain active until release/downstream consumers no
  longer require them.
- Central target source lists have not yet moved into component directories.
- Platform-neutral CBDAM/Geo algorithms are not yet separated from all
  Qt/OpenGL, network, threading, MPI, database, and service adapters.
- Install exports, package config files, ABI policy, and an external consumer
  test are future release work.
- `mod_vicrepo` and full deployment packaging do not yet have CMake parity.

## Next Steps

1. Move CMake ownership next to components without moving source directories.
2. Add dependency-boundary checks and focused algorithm tests.
3. Split platform-neutral core targets from rendering and platform adapters.
4. Add install/export/package and external-consumer validation.
5. Retire qmake only after the complete gate and release packaging are green.

## Related Documents

- `../terra-sdk/docs/ARCHITECTURE.md`
- `../terra-sdk/docs/MONOREPO_MIGRATION.md`
- `docs/BUILD_SYSTEM.md`
- `docs/CMAKE_MIGRATION_VERIFICATION.md`
- `docs/viewer_baseline/USAGE.md`
