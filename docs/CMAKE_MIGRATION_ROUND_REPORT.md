# CMake Migration Round Report

## 1. Goal and Scope

本轮 CMake 化任务的目标是建立一个可持续推进的 qmake-to-CMake 迁移闭环，而不是一次性重排源码目录、移除 qmakeconfig，或直接完成最终开源 SDK 形态。

本轮明确保留：

- Docker 作为官方可复现构建环境。
- qmake/qmakeconfig 作为当前可用的 legacy 构建路径。
- viewer、nav3d、builder、service 的现有业务验证机制。
- 当前源码目录结构与 Qt/OpenGL 依赖边界。

本轮交付重点是：按依赖方向补齐 CMake 目标、SDK smoke 测试、artifact/install parity、viewer/nav3d 端到端验证，以及第一个 Apache service module 的最小运行时 smoke。

## 2. Process Overview

```text
收敛边界
  -> CMake helper 和 Docker 入口
  -> 依赖顺序补 target
  -> SDK smoke 测试
  -> artifact/install parity
  -> builder/viewer/nav3d 业务回归
  -> service runtime smoke
  -> 文档化状态与后续边界
```

这条流程的核心原则是：每新增一个 CMake 覆盖面，都必须证明 qmake 仍可用，并且通过相同业务路径验证 CMake 输出没有偏离当前系统行为。

## 3. Processing Flow

### Step 1: 固定迁移边界

先将任务范围收敛为“项目层级构建系统迁移”：

- 不做兼容层。
- 不移动 `base/`、`cbdam/` 等源码目录。
- 不在本轮剥离 Qt/OpenGL 依赖。
- 不提前移除 qmakeconfig。

这一判断沉淀到 `docs/CMAKE_MIGRATION_PLAN.md` 和 `docs/QMAKECONFIG_CMAKE_MAPPING.md`：CMake 必须先镜像 qmakeconfig 的构建职责，再逐步替代它。

### Step 2: 建立 CMake 基础设施

在 `terra-sdk-web/cmake/` 下补齐 additive CMake helper：

- compiler options 与 legacy feature macros。
- install layout，保持 `workspace_old/output` 兼容。
- dependency discovery，包括 Qt、OpenGL、GLEW、GDAL、CURL、MPI、DB4、APXS。
- target helper，统一静态库、应用、Apache module 的输出注册。

同时保留 `build/build.sh` qmake 构建路径，新增 `build/build_cmake.sh` 作为 CMake 构建入口。

### Step 3: 自底向上补齐 CMake target

迁移顺序按依赖层级推进：

```text
spacelib/sl
  -> ratman/base
  -> Geo / VFS / CBDAM / Ratman core
  -> builders
  -> viewer / nav3d
  -> service modules
```

`spacelib` 继续使用自身 CMake 构建，`terra-sdk-web` 通过 Docker build step 导入生成的 `libsl.a` 与 headers。`ratman/base`、core、app、service targets 以 additive 方式加入，不删除原 qmake 项目。

### Step 4: 补 SDK smoke 测试

本轮优先覆盖平台无关或低 UI 依赖逻辑，包括：

- base math/XML/img/curlstream/qxml/fetcher/persistent/mpi/gl adapter。
- Geo tilemap、VICTMS/TMS resource、SRS、builder utility。
- VFS repository/local file 行为。
- CBDAM topology、cache、wavelet、color、delta/null compressor、ray intersection、priority、repository/raw image/payload layout。
- CBDAM Geo sampler/mosaic priority。
- Ratman core string utility 与 planar camera-oriented position math。

这些测试通过 `terra_sdk_cmake_smoke` 聚合，并注册到 CTest。当前 full gate 要求：

```text
100% tests passed, 0 tests failed out of 16
```

### Step 5: 建立 artifact 与 install parity

为避免 CMake target “能编译但不可交付”，本轮新增两层检查：

- `build/check_cmake_artifacts.sh`：检查 build-tree artifact 与 qmake-installed artifact 或 `cmake-only` manifest 是否一致。
- `build/check_cmake_install_artifacts.sh`：执行 staged `cmake --install`，验证 install-tree layout，不覆盖 qmake output。

artifact contract 由 `build/cmake_artifacts.tsv` 和 CMake helper 生成的 registry 共同约束。

### Step 6: 建立业务级回归门禁

验证从“能构建”扩展到“关键业务路径能跑”：

- builder CLI 参数分支与 create output parity。
- 1k terrain/texture rebuild parity。
- 用 rebuilt qmake/CMake builder outputs 启动 viewer smoke。
- qmake/CMake `vic_cbdam_viewer` smoke。
- qmake/CMake viewer interaction baseline。
- qmake/CMake `vic_ratman_nav3d` startup/data-load smoke。

统一入口为：

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh
```

### Step 7: 补 service module 最小 runtime smoke

最后补齐 `mod_victms` 的最小运行时验证：

- 新增 `build/verify_service_victms_cmake_smoke.sh`。
- 在 Docker `qt-dev-env` 内以非 root 临时 Apache 配置加载 CMake-built `mod_victms.so`。
- 验证 `/victms/`、`/victms/1.0.0/`、`/victms/1.0.0/ps-quadtree/` metadata endpoints。
- 接入 `build/verify_cmake_migration.sh`，新增开关 `RUN_SERVICE_VICTMS_SMOKE`。

该步骤只证明当前 CMake `mod_victms.so` 可被 Apache 加载并服务 metadata；完整 `deploy/server`、`mod_vicrepo`、tile image serving 和 release deployment 仍是后续阶段。

### Step 8: 文档化状态与边界

本轮同步更新或新增：

- `docs/CMAKE_MIGRATION_PLAN.md`：迁移目标、原则、阶段验收规则。
- `docs/CMAKE_MIGRATION_STATUS.md`：当前 checkpoint、验证证据、已知边界。
- `docs/CMAKE_MIGRATION_VERIFICATION.md`：full gate 与 targeted verification 命令。
- `docs/QMAKECONFIG_CMAKE_MAPPING.md`：qmakeconfig 职责到 CMake helper 的映射。
- `docs/RATMAN_BASE_SDK_READINESS.md`：base 模块 SDK readiness 审计。
- `docs/CMAKE_MIGRATION_ROUND_REPORT.md`：本轮处理流程、结果和剩余边界。

## 4. Current Deliverables

核心文档：

- `docs/CMAKE_MIGRATION_PLAN.md`
- `docs/CMAKE_MIGRATION_STATUS.md`
- `docs/CMAKE_MIGRATION_VERIFICATION.md`
- `docs/QMAKECONFIG_CMAKE_MAPPING.md`
- `docs/RATMAN_BASE_SDK_READINESS.md`
- `docs/CMAKE_MIGRATION_ROUND_REPORT.md`

核心脚本：

- `build/build_cmake.sh`
- `build/verify_cmake_migration.sh`
- `build/check_cmake_artifacts.sh`
- `build/check_cmake_install_artifacts.sh`
- `build/verify_builder_cli_smoke.sh`
- `build/verify_builder_1k_rebuild.sh`
- `build/verify_builder_1k_rebuild_viewer_smoke.sh`
- `build/verify_nav3d_1k_smoke.sh`
- `build/verify_service_victms_cmake_smoke.sh`

验证输出：

- `viewer_verify_output/cmake_migration_gate_latest.log`
- `viewer_verify_output/1k/report.html`
- `viewer_verify_output/1k_cmake/report.html`
- `viewer_verify_output/service_victms_cmake/`

## 5. Validation Evidence

本轮最终 full gate 已通过：

```bash
cd terra-sdk-web
bash build/verify_cmake_migration.sh > viewer_verify_output/cmake_migration_gate_latest.log 2>&1
```

关键 pass markers：

```text
100% tests passed, 0 tests failed out of 16
CMake artifact registry matches manifest entries.
CMake/qmake artifact parity check passed.
Staged CMake install artifact parity check passed.
CMake mod_victms service smoke passed.
Builder CLI smoke passed: qmake and CMake builder argument handling and create output matched.
1k builder rebuild verification passed.
Builder rebuild viewer smoke passed: qmake and CMake viewer loaded rebuilt outputs.
Smoke check passed: nav3d loaded terrain/texture.
CMake migration verification gate passed.
```

同时，qmake 和 CMake viewer interaction baseline 均生成 `1280x720` 截图、state JSON、summary 和 HTML report，验证摘要中失败数为 0。

## 6. Commit Trail

`terra-sdk-web` latest migration commits include:

- `60c230c test: verify CMake mod_victms runtime`
- `33fd92f test: verify staged CMake install artifacts`
- `ad6867b test: cover CBDAM ray intersections`
- `bd9a28d test: cover differential evolution minimizer`
- `cd9c170 test: cover Nelder-Mead minimizer`
- `4874943 test: cover scatter search minimizer`
- `b0627f4 test: cover math solver lifecycle`
- `eb312bb test: cover XML smoke edge cases`
- `bb49ee5 test: cover TMS root service metadata`
- `c7a3760 test: cover Geo tilemap profile contracts`
- `922aa92 test: cover CBDAM mosaic sampler priority`
- `144f1ca test: smoke viewer against rebuilt builder output`
- `0dce01b test: add 1k builder rebuild gate`
- `8dcb0bb test: verify Geo builder create output`
- `7433d5f test: add builder CLI smoke gate`

Related `ratman` fixes that enabled stricter SDK smoke coverage:

- `56f7135 fix(math): make differential evolution header usable`
- `e250d19 fix(math): make Nelder-Mead header usable`
- `c53076e cbdam: make null compressor header self-contained`
- `cec0019 viewer: stabilize verification window sizing`
- `d4dc32b Add CBDAM viewer verification mode`

## 7. Outcome

本轮完成的是一个可继续迁移的工程基线：

- qmake 仍可用。
- CMake 已覆盖当前 vertical slice。
- SDK smoke、artifact parity、install parity、builder/viewer/nav3d/service runtime smoke 已纳入统一 gate。
- 后续每个 CMake target 扩展都可以通过同一套验证机制快速判断是否破坏当前业务路径。

## 8. Remaining Boundaries

以下事项不是本轮未完成项，而是后续阶段：

- 移除 qmakeconfig。
- 将源码目录重排为开源 SDK 友好的 `src/` layout。
- 从非 UI core libraries 中剥离 Qt/OpenGL。
- 完整迁移 `deploy/server` 镜像与服务发布流程。
- 补齐 `mod_vicrepo` CMake/runtime parity。
- 验证 `mod_victms` 真实 tile image serving。
- 扩大 SDK API 与平台无关算法测试覆盖。

下一轮应继续保持同一原则：每次只扩大一个明确依赖层或一个明确业务验证面，先保 qmake 可用，再证明 CMake 等价。