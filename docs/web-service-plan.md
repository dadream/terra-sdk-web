# Web 技术验证交互服务 — 方案 v2

## 一、核心概念体系

基于对论文、代码、报告和数据集的分析，梳理出以下核心名词及其关系：

### 1. 数据集（Dataset）

两套地形+纹理数据：

| 属性 | ps | globe |
|------|-----|-------|
| 类型 | planar（平面） | cylindrical（柱面） |
| 坐标范围 | (0,0)→(16385,16385) | 全球经纬度 |
| 纹理 tilemap | ps-quadtree | blue-marble-global-geodetic |
| root 数量 | 2（1 个 diamond 对应 2 个三角形覆盖全区域） | 8 |
| patch_dim | 64 | 64 |
| height_scale | 0.0015625 | 0.015625 |
| SRS | EPSG:4326 | EPSG:4326 |

**关键点**：每套数据集 = 地形数据（Berkeley DB .root + .data + .xml）+ 纹理数据（TMS 四叉树 JPEG 瓦片），两者独立但通过 grid 坐标关联。

### 2. Berkeley DB 存储层

三层文件结构：

```
.xml   → 元数据（patch_dim, height_scale_factor, coordinate_transform, SRS）
.root  → root diamond 的 65×65 V（顶点），经 quantized_array_codec 压缩
.data  → 所有 diamond 的 64×64 H（小波系数），经 quantized_array_codec 压缩
         Key = grid_point (i, j, k) 三个 int32
```

存储格式（每个 blob）：`[uint32_t patch_data_size] + [compressed_coefficient_blob]`

压缩链路：`sl::quantized_array_codec` → `sl::fixed_rc_int_codec`（range coder），按 MSE 目标自动量化。不是报告提到的 Elias Gamma。

**关键点**：.root 存 V（可直接渲染），.data 存 H（需配合父级 V 合成）。.data 也包含 root diamond 的 key（存的是 root 的 H）。遍历所有 diamond 需从 root 出发按 DAG 拓扑推导，不能直接枚举 DB key。

### 3. Grid 坐标与 Diamond ID

- Diamond ID = 其中心点的 grid 坐标 `(i, j, k)`，三个 int32（`grid_value_t`）
- **坐标系**：grid 坐标范围 `[-2²⁸, 2²⁸]` = `[-268435456, 268435456]`，由 `grid_coord_max = 1 << 28` 定义
- **中点运算**：`midpoint(a,b) = ((a₀+b₀)>>1, (a₁+b₁)>>1, (a₂+b₂)>>1)` —— 右移 1 位实现整数除法
- **无效点标记**：`invalid_grid_point() = -(1 << 29)`，用于标记不存在的 corner

**层级隐式编码**：
- 层级编码在坐标精度中——越精细的 diamond，其中心坐标越接近整数
- `midpoint` 操作右移 1 位 → 每次 refine，坐标精度倍增（向精细方向走 1 bit）
- Morton 序用于空间局部性排序：`grid_point_morton_cmp` 将 (x,y,z) 偏移为正数后分高 16 位和低 16 位两级 Morton 编码

**规范点（canonical points）**：
- 球面/立方体：8 个规范点 = 正方体 8 个顶点，L=-2²⁸, H=+2²⁸
  - `(L,L,H) (L,H,H) (H,H,H) (H,L,H) (L,L,L) (L,H,L) (H,H,L) (H,L,L)`
- 柱面：12 个规范点，x/z 范围减半（L=-2²⁷, H=+2²⁷），y 范围完整（Ly=-2²⁸, Hy=+2²⁸）
  - 3 行（y=Ly, y=0, y=Hy）× 4 列（xz 组合：LL, HL, LH, HH）

**关键点**：URL 参数 `?i=0&j=0&k=268435456` 中 k=268435456=2²⁸ 即 grid_coord_max，是规范 corner 的 Z 坐标值，符合球面第一个 root diamond 的 corner 定义。

### 4. Diamond 拓扑结构

单个 diamond = 共享斜边的一对直角三角形，拼成正方形区域。

**细分规则**：
- 1 个 diamond
- refine 1 次 → 4 个三角形（各属 4 个不同 child diamond 的一半）
- 每个 child diamond 有 2 个父节点（不同 diamond），边界处一个父节点在有效区域外（无效）
- refine 2 次 → quad_child（覆盖 grandparent 的 1/4 区域）

**Root 拓扑**（`grid_diamond.hpp`）：
- **planar**：使用 `canonical_root(0)`，即立方体第一面 `(L,L,H) → (L,H,H) → (H,H,H) → (H,L,H)`，构成 1 个 diamond
- **spherical（立方体六面）**：`canonical_root(0..5)`，每个面 1 个 diamond = 6 个 root
  - Face Fz: (0,1,2,3) | Face Fx: (2,6,7,3) | Face Fy: (2,1,6,5) | Face Bz: (7,5,5,4) | Face Bx: (5,1,1,4) | Face By: (7,4,4,3)
  - 每个 root diamond 由 4 个 `grid_canonical_point(index)` 构成
- **cylindrical（柱面八面）**：`cylindrical_canonical_root(0..7)` = 8 个 root
  - 使用 `grid_cylindrical_canonical_point` 的 12 个规范点
  - x/z 坐标范围减半 (-2²⁷ ~ +2²⁷)，y 范围完整 (-2²⁸ ~ +2²⁸)
  - 8 个 root diamond 覆盖整个柱面

**DAG 特性**：非 root 节点最多 2 个父节点、4 个子节点——不是纯树，而是有向无环图。

**边界锁定**：构成 diamond 最长对角线和四条边界上的顶点，在所有层级中保持不变（小波滤波免疫），保证不同分辨率相邻 diamond 几何无缝。

### 5. Patch 网格与数据布局

每个 diamond 内部：
- **V**（顶点，Vertex-centered）：65×65 个高程采样点，规则排列
- **C**（单元中心，Cell-centered）：64×64 个，位于 4 个 V 的中心位置
- V 和 C 呈 **quincunx（五点梅花形）**交错
- 父 diamond 的 patch 也是 65×65，子 diamond 同样是 65×65——但覆盖子区域（1/4 面积），等效分辨率翻倍

### 6. 小波提升（Wavelet Lifting）

**正向分析（Coarsening）**：
```
H = C - P(V)         // Predict: 用 V 预测 C，H 为高频残差（64×64）
V' = V + U(H)/2      // Update: 用 H 反馈修正 V，V' 为低频顶点（65×65）
```

**逆向合成（Refinement）**：
```
V = V' - U(H)/2      // 逆 Update（Low pass first）
C = H + P(V)          // 逆 Predict（High pass）
```

**合成输入**：从 2 个父 diamond 各取三角形区域 V 拼成 65×65 filtered_l_，加上 .data 中的 64×64 H。

**滤波算子降阶规则**：
| 区域 | Predict | Update |
|------|---------|--------|
| 内部（距边界 ≥2） | neville4（12 点支持） | half_average |
| 近边界（距边界 1） | average（4 点均值） | half_average |
| 边界顶点 | 不参与（免疫） | 不参与（直接复制） |

**边界免疫**：`synthesis_in` 中边界顶点（i==0 || j==0 || i==h-1 || j==w-1）直接从 L 复制，不应用 update。这保证了跨 diamond 几何连续。

**算子公式**（纯整数，含舍入）：
- `average(v00,v01,v10,v11)` = `(sum+2)/4` or `(sum-2)/4`
- `half_average(v00,v01,v10,v11)` = `(sum+4)/8` or `(sum-4)/8` 
- `neville4(...)` = `(10*(v11+v12+v21+v22) - (8个边界点) + 16)/32` or `(x-16)/32`

### 7. 纹理 TMS 服务

- 独立于地形的 URL（mod_victms），标准 TMS 协议
- 瓦片：256×256 JPEG，四叉树文件布局 `{level}/{yh}/{yl}/{xh}/{xl}.jpg`
- 地形的 diamond 和纹理瓦片通过 **grid 坐标转换为地理坐标后映射**关联
- 两者细化独立——地形 diamond 每个 quad_child（2 次 refine）对应纹理的一次细分
- 当纹理最大层级低于地形层级时，用过程化零均值噪声填充高频（报告 6.1 节）

### 8. 运行时 LOD 选择（View-dependent Refinement）

基于视点的动态细节层次选择——决定哪些 diamond 需要细化、哪些可以粗化。

**屏幕投影误差**（`diamond_projected_error`）：
- 每个 diamond 有一个 OBB 包围体（`oriented_box<3,double>`），由 4 个角点在 min 高程 + 中心点在 max 高程构造
- `triangle_area = OBB.projected_area(view_dir) / (patch_dim² × 2)` —— 单个三角形的屏幕投影面积
- `error = sqrt(2 × triangle_area) / dist` —— 代表性三角形边的**角弧度**

**优先级堆**（双堆驱动）：
- `refinement_heap`：leaf diamond 的最大堆，按 error 降序。堆顶 = 屏幕上三角形最大的 diamond
- `coarsening_heap`：non-leaf diamond（所有子节点都是 leaf）的最小堆，按 error 升序。堆顶 = 最过度细化的 diamond
- 不可见 diamond 的 error=0（排在堆底，永不细化，等待粗化回收）

**Cut 提取**（`extract_cut`，每帧在后台线程执行）：
```
1. 若 camera 移动 → 重算所有堆优先级
2. 纹理缩放：若 tex_tile_width > patch_dim → threshold *= tex_tile_width / patch_dim
3. 细化循环（直到任一条件触发）：
   - 堆顶 error ≤ threshold → 所有 diamond 已达质量目标
   - 时间预算耗尽（25ms）
   - 解码预算耗尽（32 diamonds/frame）
   - 数据未到达（网络 pending）
4. 粗化（每 10 帧一次）：coarsening_heap 中 error < threshold 的 diamond 合并
5. 计算 data_missing_fraction = 堆中 error > threshold 的占比
```

**threshold 的完整路径**：
```
pixel_tolerance / viewport_height   → screen_tolerance_（每个像素的高度占比）
× 2 × tan(fovy/2)                   → 单个像素对应的角弧度
× pixel_tolerance                   → 容许的像素数对应角弧度
/ focus_fraction                    → 中心区域收紧（默认 0.75）
× texture_tile_width / patch_dim   → 纹理密度修正
```

**细化条件**：`diamond.error > threshold` → 三角形边在屏幕上超过容许像素数
**粗化条件**：`diamond.error < threshold` → 过度细化，可合并

**双缓冲切交换**：
- 后台线程连续运行 `extract_cut`，累积增量更新
- 每 ≥4 次增量更新或 ≥4 帧，swap 新的 cut 到渲染线程（`representation_mutex_` 保护）
- `data_missing_fraction_ == 0` 且 camera 未动 → 跳过所有工作（稳态）

**视锥剔除**：
- 6 平面测试 diamond OBB，不可见的 error=0 → 排在堆底
- 渲染时有二次可见性检查（`recompute_visibility`）——原因待定

### 9. 几何拓扑调试可视化

源自 vic_cbdam_viewer 的调试快捷键，用于直观观察 diamond 拓扑和 LOD 行为。

**包围体渲染**（B 键）：
- 每个可见 diamond 的 OBB 以白色线框绘制
- 红色竖直线穿过包围盒中心
- 用途：验证剔除正确性、观察空间细分结构

**色块模式**（P 键）：
- 每个 diamond patch 分配伪随机颜色（以 VBO id 为种子）
- 相邻不同分辨率 diamond 以不同颜色区分
- 用途：直观观察 CLOD 的 diamond 细分格局

**线框叠加**（N 键）：
- 第二遍绘制：固体地形之上叠加 `GL_LINE` 模式黑色线框
- 使用 `glPolygonOffset` 避免 z-fighting
- 用途：显示实际三角形网格密度

**LOD 控制**：
- Z / X 键：以 0.1 步长增减 pixel_tolerance，控制全局细化程度
- V 键：自适应 tolerance——当 camera 看向地平线方向时放松阈值（最多 50%），因为透视缩短使远处三角形本就密集
- R 键：启停后台 refine 线程——停止后地形冻结在当前 LOD，可逐 diamond 观察

---

## 二、API 按核心概念组织

### 概念 1：数据集管理

围绕"列出数据集、查看元数据"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/datasets` | 列出 ps 和 globe，含类型、坐标变换、root 数量、纹理 tilemap |
| `GET /api/v1/datasets/{name}` | 单个数据集完整信息 |

### 概念 2：Grid 坐标 / Diamond ID

围绕 "如何理解和操作 diamond ID"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/grid/encode?u=0&v=0&level=N` | 将 (u,v,level) 编码为 (i,j,k) diamond ID |
| `GET /api/v1/grid/decode/{i}_{j}_{k}` | 将 diamond ID 解码回 (u,v,level) 和 Morton code |
| `GET /api/v1/grid/morton?i=0&j=0&k=268435456` | Morton code 的 bit 布局图解说明 |

### 概念 3：Diamond 拓扑

围绕 "diamond 的父子关系、DAG 结构"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/diamond/{dataset}/roots` | 列出所有 root diamond（含 root_count 和每个 root 的 ID） |
| `GET /api/v1/diamond/{dataset}/{i}_{j}_{k}` | 单个 diamond 详情 |
| `GET /api/v1/diamond/{dataset}/{i}_{j}_{k}/parents` | 父 diamond 列表（最多 2 个，含无效标记） |
| `GET /api/v1/diamond/{dataset}/{i}_{j}_{k}/children` | refine 1 次后的子 diamond 列表（最多 4 个） |
| `GET /api/v1/diamond/{dataset}/{i}_{j}_{k}/quad-children` | refine 2 次后的 quad child 列表 |

### 概念 4：地形数据存取

与现有 mod_vicrepo 接口保持一致，并增加解码后的 JSON 端点。

**兼容端点（等价 Apache mod_vicrepo）**：

| 端点 | 说明 |
|------|------|
| `GET /vicrepo/{dataset}/terrain.vicrepo?check=1` | 健康检查 → `text/html` |
| `GET /vicrepo/{dataset}/terrain.vicrepo?debug=1` | 调试信息（连接状态、数据集路径、缓存统计） |
| `GET /vicrepo/{dataset}/terrain.data.vicrepo?i={x}&j={y}&k={z}` | 原始压缩 blob → `application/octet-stream` |

**新增 JSON 端点（解码后的可读数据）**：

| 端点 | 说明 |
|------|------|
| `GET /api/v1/terrain/{dataset}/root?i=0&j=0&k=268435456` | root diamond 的解码后 65×65 V 矩阵（JSON 2D 数组） |
| `GET /api/v1/terrain/{dataset}/coefficients?i=0&j=0&k=268435456` | 解码后的 64×64 H 系数矩阵 |
| `GET /api/v1/terrain/{dataset}/synthesized?i=0&j=0&k=268435456` | 完整合成结果：父 diamond V + H → 子 diamond 的 65×65 V |

### 概念 5：小波提升

围绕 "理解小波算子与小波变换公式"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/wavelet/operators` | 列出所有算子（neville4, average, half_average 等），含公式、适用条件、模板半径 |

### 概念 6：纹理 TMS

与现有 mod_victms 接口保持一致，并增加 diamond-tile 映射端点。

**兼容端点（等价 Apache mod_victms）**：

| 端点 | 说明 |
|------|------|
| `GET /victms/` | TMS 根资源 → `text/xml`（TileMapService 入口） |
| `GET /victms/1.0.0/` | 服务资源 → `text/xml`（列出所有 tilemap） |
| `GET /victms/1.0.0/{tilemap}/` | Tilemap 元数据 → `text/xml`（SRS、bbox、tile 尺寸、层级） |
| `GET /victms/1.0.0/{tilemap}/{level}/{x}/{y}.{ext}` | 纹理瓦片 JPEG → `image/jpeg` |

**新增 JSON 端点**：

| 端点 | 说明 |
|------|------|
| `GET /api/v1/texture/{dataset}/diamond-bounds/{i}_{j}_{k}` | 计算给定 diamond 的地理边界 → 对应哪些 TMS 瓦片（level+x/y 列表） |

### 概念 7：LOD 选择

围绕 "给定视点参数，哪些 diamond 需要细化"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/lod/{dataset}/projected-error?i=0&j=0&k=268435456&fovy=45&view_dist=1000` | 计算指定 diamond 在给定视点下的投影误差（角弧度） |
| `POST /api/v1/lod/{dataset}/cut` | 输入虚拟 camera 参数（位置、朝向、fov、pixel_tolerance）→ 模拟执行 cut 提取 → 返回当前 cut 中的 diamond 列表及各节点 error |
| `GET /api/v1/lod/{dataset}/diamond-bounds/{i}_{j}_{k}` | 获取 diamond 的 OBB 包围体数据（中心、半轴、角点） |
| `GET /api/v1/lod/threshold-breakdown?pixel_tol=2&viewport_h=1080&fovy=45&focus=0.75` | 演示 threshold 的完整计算链路（逐步展示每个因子） |

### 概念 8：几何拓扑调试

围绕 "观察 diamond 拓扑结构和 LOD 行为"。

| 端点 | 说明 |
|------|------|
| `GET /api/v1/debug/{dataset}/patch-colors?level=N` | 为指定层级的 diamond 生成伪随机色表（模拟 P 键功能） |
| `GET /api/v1/debug/{dataset}/bounding-volumes?level=N` | 获取指定层级各 diamond 的 OBB 数据（模拟 B 键功能） |
| `GET /api/v1/debug/{dataset}/wireframe/{i}_{j}_{k}` | 获取指定 diamond 的三角形网格边线数据（模拟 N 键功能） |

---

## 三、Web UI 页面

在 Swagger UI (`/docs`) 之外，增加面向学习的可视化页面：

| 页面 | 功能 |
|------|------|
| `/ui/datasets` | 数据集总览：ps vs globe 对比卡片（静态数据展示） |
| `/ui/diamond-explorer/{dataset}` | D3.js 力导向图展示 diamond DAG，从 root 出发展开 child |
| `/ui/texture-explorer/{dataset}` | Leaflet.js TMS 瓦片叠加 + diamond 网格线 |
| `/ui/terrain-viewer/{dataset}` | Canvas2D 渲染 tile 高度场热力图；选择 diamond → 查看 V/H 矩阵，执行合成对比父子 diamond 高度场 |
| `/ui/patch-viewer/{dataset}` | Three.js 3D 渲染单个 diamond 的 OBB、三角形网格线框、色块、边界顶点高亮 |
| `/ui/lod-simulator/{dataset}` | Three.js 3D 渲染 + 可拖拽 camera → 实时显示 cut 中 diamond 集合和 error 值 |

---

## 四、待深入（后续按需展开）

以下内容目前悬置，等需要时再通过代码或讨论明确：

- **fixed_rc_int_codec 具体比特流格式**：Python 侧是绕过（调 C++ subprocess）还是重实现
- **Morton 编码的具体 bit 布局算法**：从 grid_point.hpp 中提取
- **Diamond→TMS tile 的具体映射公式**：需要跟踪代码中 grid 坐标 → 纹理坐标的转换链
- **child_diamond 生成算法细节**：grid_diamond.hpp 中 `canonical_planar_child_diamond` 等的实现
- **渲染时二次可见性检查原因**：`terrain_model_renderer::recompute_visibility()` 为何在 cut 提取后再次做 frustum cull
- **包围体 OBB 的 `projected_area` 算法**：oriented_box 投影面积的数学实现

---

## 五、实施顺序

按概念依赖自底向上：

1. **数据集 + Grid 坐标** — 解析 .xml、实现 (i,j,k) 编码/解码（无需数据文件读写）
2. **Diamond 拓扑** — 实现 root 计算、父子导航、OBB 包围体构造（纯算法，无需数据文件读写）
3. **LOD 选择引擎** — 实现投影误差计算、双堆细化/粗化模拟（纯算法，可独立验证）
4. **Berkeley DB 访问** — Python 读 .root/.data blob（先只读不解码）
5. **小波引擎** — Python 复刻 operators + lifting（可独立验证，无需数据文件）
6. **地形解码管线** — 串联 DB 读取 → 熵解码 → 小波合成 → 输出 V
7. **纹理服务** — 透传 JPEG + diamond-tile 映射
8. **调试可视化 API** — 包围体数据、色表、线框数据
9. **Web UI** — 前端可视化页面（含 LOD 模拟器、patch 查看器）
10. **部署** — Docker + docker-compose
