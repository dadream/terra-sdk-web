# Terraviz 架构

## 项目概述

Terraviz 是 CRS4 Visual Computing Group 开发的遗留 C++ 地理空间 3D 可视化框架。它使用自适应四叉树钻石多分辨率技术，渲染带纹理和高程数据的大规模地形。代码库约 15 年历史，在特定 Docker 环境下编译。

## 依赖链（构建顺序有依赖）

### 1. Spacelib (`src/spacelib`, 库 `libsl.a`)

基础数学/算法库。矩阵运算、数组编解码、小波变换、缓冲区序列化。上层所有模块依赖它。

### 2. qmakeconfig (`src/ratman/qmakeconfig`)

共享 QMake `.pri` 配置文件，安装到 `share/vic/qmakeconfig/`。声明功能标志（xvic_curl, xvic_gdal, xvic_sl, xvic_mpi, xvic_glew 等），下游模块通过 `CONFIG +=` 引用。

### 3. Ratman Base (`src/ratman/base`, 库 `libvic_*.a`)

`vic::` 命名空间下的基础类库：

| 库 | 说明 |
|:---|:---|
| `vic_curlstream` | HTTP/curl 流式 I/O |
| `vic_fetcher` | 基于线程池的异步数据获取 |
| `vic_gl` | OpenGL 封装头 |
| `vic_img` | 图像处理、四叉树图像操作 |
| `vic_math` | 数值优化（Nelder-Mead、差分进化、分散搜索） |
| `vic_mpi` | 基于 `sl::buffer_serializer` 的 MPI 点对点通信封装 |
| `vic_persistent` | Berkeley DB 持久化 map |
| `vic_qxml` | Qt 风格 XML 文档模型 |
| `vic_xml` | XML 解析/节点迭代 |

### 4. Ratman Core (`src/ratman/ratman`, 库 `libvic_ratman.a` + 应用)

3D 渲染引擎和应用：

| 模块 | 说明 |
|:---|:---|
| `vic_cbdam_base` | 地形渲染核心：钻石图构建器、相机控制器、纹理管理器、地形模型编译、OpenGL 缓存数据渲染器、地理数据获取器（WMS, TMS, 本地） |
| `vic_cbdam_geo` | 地理参考 CBDAM（Compressed Binary Diamond Adaptive Multiresolution）数据结构 |
| `vic_geo_base` | 地理空间基础类型、坐标变换 |
| `vic_geo_srs` | 空间参考系统支持（PROJ/GDAL） |
| `vic_geo_builder` | 离线地形数据集构建工具（四叉树构建器） |
| `vic_ratman` | 3D 场景图：地形视图、相机动画、大气、罗盘、地标、书签、气象叠加、item3d、快照 |
| `vic_vfs` | 虚拟文件系统抽象 |

## 应用程序

- **vic_ratman_nav3d** (`apps/nav3d`) — Qt/OpenGL 3D 地形导航器 GUI，支持图层、书签、搜索、气象
- **vic_cbdam_viewer** (`apps/cbdam/viewer`) — 轻量级 CBDAM 地形查看器
- **vic_cbdam_mpi_builder** (`apps/cbdam/mpi_builder`) — MPI 并行地形数据集编译器
- **vic_geo_raster_quadtree_builder** (`apps/geo/geo_raster_quadtree_builder`) — 栅格四叉树预处理器

## Apache 模块

- `src/ratman/apache_mod_vicrepo` — 提供地形数据仓库服务的 Apache 模块
- `src/ratman/apache_mod_victms` — 提供 TMS 瓦片服务的 Apache 模块
