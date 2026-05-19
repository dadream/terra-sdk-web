# WS-BDAM Web 技术验证交互服务 — PRD

## 概述

基于 RATMAN/CBDAM（WS-BDAM）地形渲染系统的现有资产，构建 Web 化、服务化、可交互的技术学习与验证平台。替换现有 Apache C++ 模块（mod_vicrepo + mod_victms），用 Python FastAPI 统一提供所有 Web 服务，内置 Swagger UI 实现 Postman 式的 API 交互体验，并配套 Three.js/D3.js/Canvas2D Web 前端可视化。

## 资产清单

| 类别 | 内容 |
|------|------|
| C++ 代码库 | `workspace_old/` — SL(Spacelib) + RATMAN 框架、vic_cbdam_viewer/nav3d Viewer |
| Apache 模块 | mod_vicrepo（地形服务）、mod_victms（TMS 纹理服务） |
| 数据集 ps | 地形 `height_tol0.{xml,data,root}` + 纹理 `ps-quadtree/`（四叉树 JPEG）|
| 数据集 globe | 地形 `global_srtm_tol2.{xml,data,root}` + 纹理 `blue-marble-global-geodetic/` |
| 技术报告 | `docs/report.md`、`docs/web3d2007-wsbdam.pdf` |

## 一、核心概念体系

### 1. 数据集（Dataset）

| 属性 | ps | globe |
|------|-----|-------|
| 类型 | planar（平面） | cylindrical（柱面） |
| 坐标范围 | (0,0)→(16385,16385) | 全球经纬度 |
| 纹理 tilemap | ps-quadtree | blue-marble-global-geodetic |
| root 数量 | 1 个 diamond | 8 个 diamond |
| patch_dim | 64 | 64 |
| height_scale | 0.0015625 | 0.015625 |
| SRS | EPSG:4326 | EPSG:4326 |

每套数据集 = 地形数据（Berkeley DB .root + .data + .xml）+ 纹理数据（TMS 四叉树 JPEG 瓦片），两者独立但通过 grid 坐标关联。

### 2. Berkeley DB 存储层

```
.xml   → 元数据（patch_dim, height_scale_factor, coordinate_transform, SRS）
.root  → root diamond 的 65×65 V（顶点），经 quantized_array_codec 压缩
.data  → 所有 diamond 的 64×64 H（小波系数），经 quantized_array_codec 压缩
         Key = grid_point (i, j, k) 三个 int32
```

存储格式（每个 blob）：`[uint32_t patch_data_size] + [compressed_coefficient_blob]`

压缩链路：`sl::quantized_array_codec` → `sl::fixed_rc_int_codec`（range coder），按 MSE 目标自动量化。

**.root 存 V（可直接渲染），.data 存 H（需配合父级 V 合成）。.data 也包含 root diamond 的 key。遍历所有 diamond 需从 root 出发按 DAG 拓扑推导。**

### 3. Grid 坐标与 Diamond ID

- Diamond ID = 其中心点的 grid 坐标 `(i, j, k)`，三个 int32
- 坐标范围 `[-2²⁸, 2²⁸]` = `[-268435456, 268435456]`（`grid_coord_max = 1 << 28`）
- 中点运算：`midpoint(a,b) = ((a₀+b₀)>>1, (a₁+b₁)>>1, (a₂+b₂)>>1)`
- 无效点标记：`-(1 << 29)`
- 层级隐式编码在坐标精度中——每次 refine 坐标精度倍增（midpoint 右移 1 位）
- Morton 序：分高 16 位 + 低 16 位两级编码

**规范点**：
- 球面/立方体（8 个）：正方体 8 顶点，L=-2²⁸, H=+2²⁸
- 柱面（12 个）：x/z 范围减半（±2²⁷），y 范围完整（±2²⁸），3 行 × 4 列

### 4. Diamond 拓扑结构

单个 diamond = 共享斜边的一对直角三角形，拼成正方形区域。

**细分规则**：
- refine 1 次 → 4 个三角形 → 各属 4 个不同 child diamond 的一半
- 每个 child diamond 有 2 个父节点（不同 diamond），边界处一个父节点在有效区域外（无效）
- refine 2 次 → quad_child（覆盖 grandparent 的 1/4 区域）

**Root 拓扑**：
- planar：`canonical_root(0)`，立方体第一面 = 1 个 diamond
- spherical：`canonical_root(0..5)`，立方体六面 = 6 个 diamond
- cylindrical：`cylindrical_canonical_root(0..7)` = 8 个 diamond，x/z 范围减半

**DAG 特性**：非 root 节点最多 2 个父节点、4 个子节点——不是纯树。

**边界锁定**：构成 diamond 最长对角线和四条边界上的顶点，在所有层级中保持不变（小波滤波免疫），保证几何无缝。

### 5. Patch 网格与数据布局

每个 diamond 内部：
- **V**（顶点）：65×65 个高程采样点，规则排列
- **C**（单元中心）：64×64 个，位于 4 个 V 的中心位置
- V 和 C 呈 **quincunx（五点梅花形）**交错
- 父子 diamond 的 patch 均为 65×65 V + 64×64 C——子 diamond 覆盖 1/4 面积，等效分辨率翻倍

### 6. 小波提升（Wavelet Lifting）

**正向分析（Coarsening）**：
```
H = C - P(V)         // Predict: 用 V 预测 C，H 为高频残差（64×64）
V' = V + U(H)/2      // Update: 用 H 反馈修正 V，V' 为低频顶点（65×65）
```

**逆向合成（Refinement）**：
```
V = V' - U(H)/2      // 逆 Update（Low pass first）
C = H + P(V)         // 逆 Predict（High pass）
```

**合成输入**：从 2 个父 diamond 各取三角形区域 V 拼成 65×65 filtered_l_，加上 .data 中的 64×64 H。

**滤波算子降阶规则**：
| 区域 | Predict | Update |
|------|---------|--------|
| 内部（距边界 ≥2） | neville4（12 点支持） | half_average |
| 近边界（距边界 1） | average（4 点均值） | half_average |
| 边界顶点 | 不参与（免疫） | 不参与（直接复制） |

**边界免疫**：边界顶点（i==0 || j==0 || i==h-1 || j==w-1）直接从 L 复制，不应用 update。

**算子公式**（纯整数运算）：
- `neville4(...)` = `(10*(v11+v12+v21+v22) - (v01+v02+v10+v20+v13+v23+v31+v32) ± 16) / 32`
- `average(v00,v01,v10,v11)` = `(sum ± 2) / 4`
- `half_average(v00,v01,v10,v11)` = `(sum ± 4) / 8`

### 7. 纹理 TMS 服务

- 独立于地形的 URL（原 mod_victms），标准 TMS 协议
- 瓦片：256×256 JPEG，四叉树文件布局 `{level:02d}/{yh:04d}/{yl:04d}/{xh:04d}/{xl:04d}.jpg`
- 地形的 diamond 和纹理瓦片通过 grid 坐标转换为地理坐标后映射关联
- 两者细化独立——地形 diamond 每个 quad_child（2 次 refine）对应纹理的一次细分

### 8. 运行时 LOD 选择

**屏幕投影误差**（`diamond_projected_error`）：
- 每个 diamond 有一个 OBB 包围体（`oriented_box<3,double>`）
- `triangle_area = OBB.projected_area(view_dir) / (patch_dim² × 2)`
- `error = sqrt(2 × triangle_area) / dist` —— 代表性三角形边的**角弧度**

**优先级堆**（双堆驱动）：
- `refinement_heap`：leaf diamond 的最大堆（error 降序），堆顶 = 屏幕上三角形最大的 diamond
- `coarsening_heap`：non-leaf diamond 的最小堆（error 升序），堆顶 = 最过度细化的 diamond
- 不可见 diamond 的 error=0（堆底，永不细化）

**threshold 计算链路**：
```
pixel_tolerance / viewport_height    → screen_tolerance_
× 2 × tan(fovy/2)                   → 单像素对应角弧度
/ focus_fraction (默认 0.75)        → 中心区域收紧
× texture_tile_width / patch_dim    → 纹理密度修正
```

**Cut 提取**（`extract_cut`，后台线程每帧执行）：
1. Camera 移动 → 重算所有堆优先级
2. 细化循环（直到任一终止）：
   - 堆顶 error ≤ threshold → 所有 diamond 达标
   - 时间预算耗尽（25ms）
   - 解码预算耗尽（32 diamonds/frame）
   - 数据未到达
3. 粗化（每 10 帧一次）：coarsening_heap 中 error < threshold 的合并
4. `data_missing_fraction` = 堆中 error > threshold 的占比

**双缓冲切交换**：每 ≥4 次增量更新或 ≥4 帧 swap 到渲染线程。`data_missing_fraction == 0` 且 camera 未动 → 稳态跳过。

### 9. 几何拓扑调试可视化

源自 vic_cbdam_viewer 的调试快捷键：

| 按键 | 功能 | 用途 |
|------|------|------|
| B | 包围体渲染（白色 OBB 线框 + 红色中心线） | 验证剔除、观察空间细分 |
| P | 色块模式（每个 diamond 随机色，VBO id 种子） | 观察 CLOD 细分格局 |
| N | 线框叠加（GL_LINE 第二遍 + polygon offset） | 显示三角形网格密度 |
| Z/X | pixel_tolerance ±0.1 | 控制全局细化程度 |
| V | 自适应 tolerance（地平线方向放松 ≤50%） | 透视缩短优化 |
| R | 启停后台 refine 线程 | 冻结 LOD 观察 |

---

## 二、API 端点设计

### 数据集管理

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/datasets` | `application/json` | 列出所有数据集 |
| `GET` | `/api/v1/datasets/{name}` | `application/json` | 单个数据集完整信息 |

### Grid 坐标 / Diamond ID

| Method | Path | 说明 |
|--------|------|------|
| `GET` | `/api/v1/grid/encode?u={x}&v={y}&level={l}` | (u,v,level) → (i,j,k) diamond ID |
| `GET` | `/api/v1/grid/decode/{i}_{j}_{k}` | (i,j,k) → (u,v,level) + Morton code |
| `GET` | `/api/v1/grid/morton?i={x}&j={y}&k={z}` | Morton code bit 布局图解 |

### Diamond 拓扑

| Method | Path | 说明 |
|--------|------|------|
| `GET` | `/api/v1/diamond/{dataset}/roots` | 列出所有 root diamond |
| `GET` | `/api/v1/diamond/{dataset}/{i}_{j}_{k}` | diamond 详情（corners、id、is_valid、fragment、has_root_data/has_data） |
| `GET` | `/api/v1/diamond/{dataset}/{i}_{j}_{k}/parents` | 父 diamond 列表（含无效标记） |
| `GET` | `/api/v1/diamond/{dataset}/{i}_{j}_{k}/children` | refine 1 次后子 diamond 列表 |
| `GET` | `/api/v1/diamond/{dataset}/{i}_{j}_{k}/quad-children` | refine 2 次后 quad child 列表 |

### 地形数据存取（兼容 mod_vicrepo + 新增 JSON）

**兼容端点**（等价 Apache mod_vicrepo）：

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/vicrepo/{dataset}/terrain.vicrepo?check=1` | `text/html` | 健康检查 |
| `GET` | `/vicrepo/{dataset}/terrain.vicrepo?debug=1` | `text/html` | 调试信息 |
| `GET` | `/vicrepo/{dataset}/terrain.data.vicrepo?i={x}&j={y}&k={z}` | `application/octet-stream` | 原始压缩 blob（含 `[uint32_t size]` 头） |

**新增 JSON 端点**：

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/terrain/{dataset}/root?i={x}&j={y}&k={z}` | `application/json` | 解码后 65×65 V 矩阵 |
| `GET` | `/api/v1/terrain/{dataset}/coefficients?i={x}&j={y}&k={z}` | `application/json` | 解码后 64×64 H 矩阵 |
| `GET` | `/api/v1/terrain/{dataset}/synthesized?i={x}&j={y}&k={z}` | `application/json` | 合成结果：父 V + H → 子 65×65 V |

### 小波算子

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/wavelet/operators` | `application/json` | 算子列表（公式、适用条件、模板半径） |

### 纹理 TMS（兼容 mod_victms + 新增 JSON）

**兼容端点**（等价 Apache mod_victms）：

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/victms/` | `text/xml` | TMS 根资源 |
| `GET` | `/victms/1.0.0/` | `text/xml` | 服务资源（列出 tilemap） |
| `GET` | `/victms/1.0.0/{tilemap}/` | `text/xml` | Tilemap 元数据 |
| `GET` | `/victms/1.0.0/{tilemap}/{level}/{x}/{y}.{ext}` | `image/jpeg` | JPEG 瓦片 |

**新增 JSON 端点**：

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/texture/{dataset}/diamond-bounds/{i}_{j}_{k}` | `application/json` | diamond 地理边界 → 对应 TMS 瓦片列表 |

### LOD 选择

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/lod/{dataset}/projected-error?i={x}&j={y}&k={z}&fovy=45&view_dist=1000` | `application/json` | 指定 diamond 的投影误差 |
| `POST` | `/api/v1/lod/{dataset}/cut` | `application/json` | 输入 camera 参数 → 全量收敛 cut（diamond 列表 + error） |
| `GET` | `/api/v1/lod/{dataset}/diamond-bounds/{i}_{j}_{k}` | `application/json` | diamond 的 OBB 包围体（中心、半轴、角点） |
| `GET` | `/api/v1/lod/threshold-breakdown?pixel_tol=2&viewport_h=1080&fovy=45&focus=0.75` | `application/json` | threshold 逐步计算链路演示 |

### 几何拓扑调试

| Method | Path | Content-Type | 说明 |
|--------|------|-------------|------|
| `GET` | `/api/v1/debug/{dataset}/patch-colors?level={l}` | `application/json` | 伪随机色表（模拟 P 键） |
| `GET` | `/api/v1/debug/{dataset}/bounding-volumes?level={l}` | `application/json` | OBB 包围体列表（模拟 B 键） |
| `GET` | `/api/v1/debug/{dataset}/wireframe/{i}_{j}_{k}` | `application/json` | 三角形网格边线（模拟 N 键） |

---

## 三、Web UI 页面

按简单到复杂排序：

| 页面 | 技术 | 功能 |
|------|------|------|
| `/ui/datasets` | 静态 HTML | 数据集对比卡片 |
| `/ui/diamond-explorer/{dataset}` | D3.js | 力导向图展示 diamond DAG，从 root 展开 child |
| `/ui/texture-explorer/{dataset}` | Leaflet.js | TMS 瓦片叠加 + diamond 网格线 |
| `/ui/terrain-viewer/{dataset}` | Canvas2D | 高度场热力图 + V/H 矩阵查看 + 合成对比 |
| `/ui/patch-viewer/{dataset}` | Three.js | 3D 渲染单个 diamond：OBB、线框、色块、边界高亮 |
| `/ui/lod-simulator/{dataset}` | Three.js | 3D 渲染 + 可拖拽 camera → 实时 cut 和 error 值 |

---

## 四、技术决策

| 决策 | 选项 | 理由 |
|------|------|------|
| 后端框架 | Python FastAPI | 内置 Swagger UI，Python 便于展示算法逻辑 |
| 数据访问 | Python `berkeleydb` 包 | 直接随机访问 .root/.data，Docker 内编译依赖 |
| 熵解码 | C++ CLI subprocess | 链接 libsl，blob → JSON int32 数组 |
| C++ subprocess 粒度 | 单个 tile 解码 | 学习场景逐个查询，开销可接受 |
| 小波变换 | Python 纯实现 | C++ 只做熵解码，矩阵填充/synthesis 全在 Python |
| Grid/Morton | Python 纯实现 | 纯位运算，便于前端交互展示 |
| LOD cut 模式 | 全量收敛（分步后续） | 优先交付确定性结果 |
| Web UI 3D | Three.js | WebGL 渲染 OBB + 高度场 |
| 小波数据源 | ps/globe 真实数据 | 不用用户输入 2D 数组 |
| 部署 | FastAPI 独立容器 | Apache 仅作为开发验证对照组 |
| API 兼容 | 保留原 Apache URL | `/vicrepo/...` 和 `/victms/...` 路径一致，新增 `/api/v1/...` |

---

## 五、待深入项

- `fixed_rc_int_codec` 具体比特流格式 → C++ subprocess 封装
- Morton 编码 bit 布局算法 → grid_point.hpp 提取
- Diamond→TMS tile 映射公式 → grid 坐标 → 纹理坐标转换链
- `child_diamond` 生成算法 → `canonical_planar_child_diamond` 等
- 渲染时二次可见性检查原因 → 待定
- OBB 的 `projected_area` 算法 → oriented_box 投影面积实现

---

## 六、实施顺序

1. **数据集 + Grid 坐标** — 解析 .xml、实现 (i,j,k) 编码/解码
2. **Diamond 拓扑** — root 计算、父子导航、OBB 包围体构造
3. **LOD 选择引擎** — 投影误差计算、双堆细化/粗化模拟
4. **Berkeley DB 访问** — Python berkeleydb 读 .root/.data blob
5. **C++ 熵解码工具** — blob → JSON int32 数组
6. **小波引擎** — Python 复刻 operators + lifting
7. **地形解码管线** — DB 读取 → 熵解码 → 小波合成 → 输出 V
8. **纹理服务** — 透传 JPEG + diamond-tile 映射
9. **调试可视化 API** — 包围体、色表、线框
10. **Web UI** — 前端页面（由简到繁）
11. **部署** — Docker + docker-compose

---

## 七、验证方案

1. **API 兼容验证**：`/vicrepo/...` 和 `/victms/...` 响应与现有 Apache 模块逐字节一致
2. **小波算法验证**：Python 算子输出与 C++ `diamond_operator.hpp` 对照，tolerance = ±1
3. **LOD 算法验证**：给定 camera 参数，cut 结果与 vic_cbdam_viewer 运行结果一致
4. **Web UI 验证**：浏览器手动操作 Swagger UI (`/docs`) + 自定义 UI (`/ui/`)
