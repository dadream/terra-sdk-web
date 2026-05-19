# 构建产出物与部署说明

全部产出物由 `build_all.sh` 安装到 `workspace_old/output/`。Apache 模块需独立构建。

## 1. 可执行文件 (`output/bin/`)

| 文件 | 用途 | 部署角色 |
|:---|:---|:---|
| `vic_ratman_nav3d` | Qt/OpenGL 3D 地形导航器 GUI | 终端用户交互式浏览 |
| `vic_cbdam_viewer` | 轻量级 CBDAM 地形查看器 | 快速地形预览 |
| `vic_cbdam_mpi_builder` | MPI 并行地形数据集编译工具 | 服务端离线数据预处理 |
| `vic_geo_raster_quadtree_builder` | 栅格四叉树预处理工具 | 服务端离线数据预处理 |

### 运行时依赖

- `lib64/*.a` — 全部以静态链接方式编入可执行文件
- Qt 5 运行时库（容器内提供）
- OpenGL / GLU
- MPI 运行时（仅 builder）
- GDAL、PROJ（仅 builder / viewer）

## 2. 静态库 (`output/lib64/`，共 18 个)

| 库文件 | 所属层 | 用途 |
|:---|:---|:---|
| `libsl.a` | Spacelib | 基础数学/算法：矩阵、编解码、小波、序列化 |
| `libvic_curlstream.a` | Base | HTTP/curl 流式 I/O |
| `libvic_fetcher.a` | Base | 异步数据获取与线程池 |
| `libvic_gl.a` | Base | OpenGL / GLU 封装 |
| `libvic_img.a` | Base | 图像处理与四叉树图像操作 |
| `libvic_math.a` | Base | 数值优化算法 |
| `libvic_mpi.a` | Base | MPI 点对点通信封装 |
| `libvic_persistent.a` | Base | Berkeley DB 持久化 map |
| `libvic_qxml.a` | Base | Qt 风格 XML 文档模型 |
| `libvic_xml.a` | Base | XML 解析与节点迭代 |
| `libvic_cbdam_base.a` | Core | 地形渲染核心 |
| `libvic_cbdam_geo.a` | Core | CBDAM 地理数据采样器 |
| `libvic_geo_base.a` | Core | 地理空间基础类型与 TMS 资源 |
| `libvic_geo_srs.a` | Core | 空间参考系统（PROJ/GDAL） |
| `libvic_geo_builder.a` | Core | 离线地形构建工具 |
| `libvic_ratman.a` | Core | 3D 场景图 |
| `libvic_vfs.a` | Core | 虚拟文件系统抽象 |

`output/lib/` 目录包含 `libsl.a` 以及为解决 QMake 链接竞态从 `lib64/` 软链接进来的部分库副本。

## 3. 头文件 (`output/include/`)

对外暴露的 C++ 头文件，按命名空间组织：
- `sl/` — Spacelib（~120 个头文件）
- `vic/cbdam/` — CBDAM 渲染与地理数据
- `vic/geo/` — 地理空间基础、构建工具、空间参考
- `vic/curlstream/`, `vic/fetcher/`, `vic/gl/`, `vic/img/`, `vic/math/`, `vic/mpi/`, `vic/persistent/`, `vic/qxml/`, `vic/xml/` — Base 层各模块
- `vic/ratman/` — 场景图
- `vic/vfs/` — 虚拟文件系统

## 4. QMake 配置 (`output/share/`)

- `share/vic/qmakeconfig/` — 功能标志 `.pri` 文件（如 `xvic_gdal.pri`, `xvic_mpi.pri`）
- `share/vic/qmake/` — 各模块的链接 `.pri` 文件，下游项目通过 `CONFIG += vic_xxx` 引用

## 5. Apache 扩展模块（独立构建）

Apache 模块**不包含在 `build_all.sh` 流程中**，需在 Apache 服务器所在主机上手动构建。两者均生成 `.so` 动态模块，由 Apache 加载。

### 5.1 mod_vicrepo — 地形数据仓库服务

- **源文件**: `src/ratman/apache_mod_vicrepo/mod_vicrepo.cpp`
- **构建**: `make`（使用 `apxs`）
- **产出物**: `mod_vicrepo.so`
- **依赖**: `libvic_vfs.a`, `libsl.a`
- **Apache 配置**: `99_mod_vicrepo.conf`

```
LoadModule vicrepo_module modules/mod_vicrepo.so
<Location ~ "/vicrepo/.*\.vicrepo">
  SetHandler vicrepo
</Location>
```

**作用**: 将 terrain `.data` 仓库文件通过 HTTP 协议暴露给远程客户端。`vic_ratman_nav3d` 和 `vic_cbdam_viewer` 通过 `vic_vfs` 网络文件系统，向该模块发起 HTTP Range 请求，按需获取地形数据块，实现大规模地形数据的流式加载。

### 5.2 mod_victms — TMS 瓦片服务

- **源文件**: `src/ratman/apache_mod_victms/mod_victms.cpp`
- **构建**: `make standalone && make`（先用 standalone 目标拉取依赖源文件）
- **产出物**: `mod_victms.so`
- **独立模式**: 打包了 tinyxml + `vic::xml::document` + `tilemap_config`，不依赖外部 Ratman 库
- **Apache 配置**: `99_mod_victms.conf`

```
LoadModule victms_module modules/mod_victms.so
<Location ~ "/victms/.*$">
  SetHandler victms
</Location>
```

**作用**: 实现 TMS（Tile Map Service）协议，将四叉树纹理瓦片通过 HTTP 提供给客户端。`vic_ratman_nav3d` 通过 `wms_geoimage_quad_fetcher` 请求该服务获取纹理数据。

### 5.3 部署架构

```
客户端（nav3d / viewer）                  服务端（Apache HTTPD）
┌─────────────────────────┐            ┌──────────────────────────┐
│ vic_vfs (network mode)  │──HTTP────→│ mod_vicrepo.so           │
│   Range 请求地形数据块   │            │   → terrain.data 仓库     │
│                         │            │                          │
│ victms_geoimage_quad_   │──HTTP────→│ mod_victms.so            │
│   fetcher 请求纹理瓦片   │            │   → quadtree 纹理目录     │
└─────────────────────────┘            └──────────────────────────┘
```
