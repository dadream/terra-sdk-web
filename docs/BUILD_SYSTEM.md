# 构建系统

## 构建环境 (Docker)

**必须**在 `qt-dev-env` Docker 容器中编译（Ubuntu 20.04, Qt 5, OpenMPI, GDAL, GLEW, Berkeley DB, libcurl, PROJ）。

`workspace_old` 目录映射到容器内 `/wksp`。

## 构建系统

两个子系统：
- **Spacelib** (`src/spacelib`) — CMake
- **Ratman 框架** (`src/ratman`) — QMake (Qt5)

## 常用命令

```bash
# 全量构建（在项目根目录执行，启动 Docker 并调用 build_all.sh）
./workspace_old/build.sh

# 容器内全量构建
./workspace_old/build_all.sh

# 清理所有构建产物
./workspace_old/clean.sh

# 启动查看器 GUI 进行可视化验证（需要 X11 转发）
./workspace_old/verify_viewer_gui.sh
```

## 构建产物

全部安装在 `workspace_old/output/` 下。

### bin/ — 可执行文件

| 可执行文件 | 用途 |
|:---|:---|
| `vic_ratman_nav3d` | Qt/OpenGL 3D 地形导航器 GUI（核心应用） |
| `vic_cbdam_viewer` | 轻量级 CBDAM 地形查看器 |
| `vic_cbdam_mpi_builder` | MPI 并行地形数据集编译工具 |
| `vic_geo_raster_quadtree_builder` | 栅格四叉树预处理工具 |

### lib64/ — 静态库（全部 `.a`，共 18 个）

| 库 | 用途 |
|:---|:---|
| `libvic_cbdam_base` | 地形渲染核心：钻石图、相机、纹理管理、OpenGL 渲染、数据获取 |
| `libvic_cbdam_geo` | 地理参考 CBDAM 数据结构的 map sampler |
| `libvic_geo_base` | 地理空间基础类型、TMS 瓦片资源、坐标约定 |
| `libvic_geo_srs` | 空间参考系统（PROJ/GDAL 封装） |
| `libvic_geo_builder` | 离线地形构建工具：四叉树处理、MPI 并行构建、重投影 |
| `libvic_ratman` | 3D 场景图：地形视图、相机动画、大气、罗盘、地标、书签、气象、快照 |
| `libvic_vfs` | 虚拟文件系统抽象（本地/网络） |
| `libvic_curlstream` | HTTP/curl 流式 I/O |
| `libvic_fetcher` | 异步数据获取与线程池 |
| `libvic_gl` | OpenGL / GLU 封装头 |
| `libvic_img` | 图像处理、四叉树图像操作 |
| `libvic_math` | 数值优化（Nelder-Mead、差分进化、分散搜索） |
| `libvic_mpi` | MPI 点对点通信封装（基于 `sl::buffer_serializer`） |
| `libvic_persistent` | Berkeley DB 持久化 map |
| `libvic_qxml` | Qt 风格 XML 文档模型 |
| `libvic_xml` | XML 解析与节点迭代 |

### lib/ — 静态库（子集，含 `libsl.a`）

`lib/` 目录包含 Spacelib（`libsl.a`）以及 `build_all.sh` 为解决链接竞态从 `lib64/` 软链接进来的部分 Ratman 库。

`libsl.a` 是基础数学/算法库：
- 线性代数（向量、矩阵、四元数、仿射/投影/刚体映射）
- 数组编解码（算术编码、小波变换、EZC、HIDWT、JPEG-LS）
- 几何计算（凸包、三角剖分、KD-tree、八叉树、包围体）
- 序列化与缓冲区 I/O、线程、计时、内存池

### include/ — C++ 头文件

按命名空间组织：
- `sl/` — Spacelib 头文件（~120 个，涵盖上述全部功能）
- `vic/cbdam/base/` — CBDAM 渲染核心头文件
- `vic/cbdam/geo/` — CBDAM 地理数据采样器
- `vic/curlstream/` — HTTP/curl 流
- `vic/fetcher/` — 异步数据获取
- `vic/geo/base/` — 地理基础（TMS 资源）
- `vic/geo/builder/` — 地形构建工具
- `vic/geo/srs/` — 空间参考系统
- `vic/gl/` — OpenGL 封装
- `vic/img/` — 图像处理
- `vic/math/` — 数值优化
- `vic/mpi/` — MPI 通信
- `vic/persistent/` — 持久化存储
- `vic/qxml/` — Qt XML
- `vic/ratman/` — 场景图（视图、动画、书签、气象等）
- `vic/vfs/` — 虚拟文件系统
- `vic/xml/` — XML 解析

### share/ — QMake 配置

- `share/vic/qmakeconfig/` — xvic 功能标志 `.pri` 文件（xvic_curl, xvic_gdal, xvic_mpi 等）
- `share/vic/qmake/` — 各模块的 `.pri` 文件，供下游项目引用

### 构建日志

`workspace_old/build/logs/build_YYYYMMDD_HHMMSS.log`

## 关键构建问题

- **QMake 并发竞态**: `ratman/ratman` 内部库依赖关系 QMake 无法正确串行化。`build_all.sh` 在编译和链接步骤之间（步骤 5-6）手动将 `.a` 文件同步到 `output/lib/` 来规避。
- **Spacelib 测试禁用**: 现代 GCC 对 `std::swap` 的严格检查导致 `sl` 测试集报错。构建脚本传递 `-DSL_TEST=OFF`。
- **PREFIX 传播**: QMake 运行前在 `build/` 中写入 `.qmake.cache` 文件，强制 `PREFIX` 传递到所有子项目。
- **编译器**: 通过 `QMAKE_CXX`/`QMAKE_CC`/`QMAKE_LINK` 环境变量使用 MPI 封装编译器（`mpicxx`, `mpicc`）。
