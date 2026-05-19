# Terraviz 服务端 API 文档

## 概述

Terraviz 服务端基于 Apache HTTPD，通过两个自定义模块提供地形数据和纹理瓦片服务。

- **mod_vicrepo** — 地形高程数据仓库服务
- **mod_victms** — TMS (Tile Map Service) 纹理瓦片服务

所有接口基于 HTTP/1.1，无认证要求。

---

## 1. mod_vicrepo — 地形数据服务

Handler: `vicrepo`

### 1.1 健康检查

```
GET /vicrepo/{dataset}/terrain.vicrepo?check=1
```

**响应:** `200 OK`，Content-Type: text/html
```html
<HTML><BODY>mod_vicrepo installed</BODY></HTML>
```

### 1.2 调试信息

```
GET /vicrepo/{dataset}/terrain.vicrepo?debug=1
```

**响应:** `200 OK`，包含连接状态、数据集路径、当前缓存等调试信息。

### 1.3 获取地形瓦片

```
GET /vicrepo/{dataset}/terrain.data.vicrepo?i={x}&j={y}&k={z}
```

**参数:**

| 参数 | 类型 | 说明 |
|:---|:---|:---|
| `i` | int32 | 四叉树层级（level） |
| `j` | int32 | 瓦片 X 坐标 |
| `k` | int32 | 瓦片 Y 坐标 |

**响应:** `200 OK`，Content-Type: application/octet-stream（原始二进制 CBDAM 数据块）

**数据集：**

| 数据集 | 路径 | 说明 |
|:---|:---|:---|
| ps | `/vicrepo/ps/terrain.data.vicrepo` | PS 地区 16k 高程数据 |
| globe | `/vicrepo/globe/terrain.data.vicrepo` | 全球 SRTM 高程数据 |

### 1.4 URL 映射逻辑

1. Apache 接收到 `.vicrepo` 后缀的 URL，触发 `vicrepo` handler
2. 模块去除 `.vicrepo` 后缀，得到数据文件路径
3. 通过 `vic::vfs::repository` 打开对应的 `.data` 文件（Berkeley DB 格式）
4. 以 `(i, j, k)` 三元组为 key 查询数据块
5. 返回原始二进制数据

---

## 2. mod_victms — TMS 纹理瓦片服务

Handler: `victms`

### 2.1 TMS 根资源

```
GET /victms/
```

**响应:** `200 OK`，Content-Type: text/xml
```xml
<?xml version="1.0" encoding="UTF-8" ?>
<Services>
  <TileMapService title="VICTMS server" version="1.0.0"
    href="http://{host}/victms/1.0.0/" />
</Services>
```

### 2.2 服务资源（列出所有瓦片集）

```
GET /victms/1.0.0/
```

**响应:** `200 OK`，Content-Type: text/xml

列出 `config.xml` 中配置的所有 tilemap：
```xml
<?xml version="1.0" encoding="UTF-8" ?>
<TileMapService version="1.0.0" services="http://{host}/victms/">
  <TileMaps>
    <TileMap title="ps-quadtree" srs="EPSG:4326" profile="none"
      href="http://{host}/victms/1.0.0/ps-quadtree/" />
    <TileMap title="blue-marble-global-geodetic" srs="EPSG:4326"
      profile="global-geodetic"
      href="http://{host}/victms/1.0.0/blue-marble-global-geodetic/" />
  </TileMaps>
</TileMapService>
```

### 2.3 瓦片集元数据

```
GET /victms/1.0.0/{tilemap}/
```

**参数:**

| 参数 | 说明 |
|:---|:---|
| `tilemap` | 瓦片集名称（如 `ps-quadtree`, `blue-marble-global-geodetic`） |

**响应:** `200 OK`，Content-Type: text/xml

包含：SRS、包围盒、瓦片尺寸、MIME 类型、各层级的 units-per-pixel、TileSet URL。

### 2.4 获取纹理瓦片

```
GET /victms/1.0.0/{tilemap}/{level}/{x}/{y}.{ext}
```

**参数:**

| 参数 | 类型 | 说明 |
|:---|:---|:---|
| `tilemap` | string | 瓦片集名称 |
| `level` | int | 四叉树层级（0-26） |
| `x` | int | 瓦片 X 坐标 |
| `y` | int | 瓦片 Y 坐标 |
| `ext` | string | 文件扩展名（jpg） |

**文件路径约定（VIC 格式）:**

文件系统中瓦片路径为:
```
{root}/{level:02d}/{yh:04d}/{yl:04d}/{xh:04d}/{xl:04d}.{ext}
```

其中:
- `yh = y / 4096`, `yl = y % 4096`
- `xh = x / 4096`, `xl = x % 4096`

每个层级最多 256 个目录项，避免单个目录文件过多。

**响应:**

- `200 OK`，Content-Type: image/jpeg，附带 Cache-Control/Expires 头（缓存一周）
- `404 Not Found` — 瓦片不存在
- `400 Bad Request` — 参数格式错误

### 2.5 config.xml 格式

服务端在 `/victms/config.xml` 中查找 tilemap 配置：

```xml
<?xml version="1.0" encoding="UTF-8" ?>
<victms>
  <tilemap
    name="ps-quadtree"
    profile="none"
    mime-type="image/jpeg"
    extension="jpg"
    max-level="26"
    srs="EPSG:4326"
    bbox_lo_0="0" bbox_lo_1="0"
    bbox_hi_0="16384" bbox_hi_1="16384"
    nu="1" nv="1"
    img_width="256" img_height="256"
  />
  <tilemap
    name="blue-marble-global-geodetic"
    profile="global-geodetic"
    mime-type="image/jpeg"
    extension="jpg"
    max-level="26"
  />
</victms>
```

| 属性 | 必需 | 说明 |
|:---|:---|:---|
| `name` | 是 | tilemap 名称，对应 URL 中的 `{tilemap}` |
| `profile` | 是 | TMS profile（global-geodetic / none） |
| `mime-type` | 是 | 瓦片 MIME 类型（通常 image/jpeg） |
| `extension` | 是 | 瓦片文件扩展名 |
| `max-level` | 是 | 最大四叉树层级 |
| `srs` | 否 | 空间参考系统（如 EPSG:4326） |
| `img_width` | 否 | 瓦片像素宽度（默认 256） |
| `img_height` | 否 | 瓦片像素高度（默认 256） |

---

## 3. 可用数据集

| 数据集 | Tilemap 名 | 高程 URL | 覆盖范围 |
|:---|:---|:---|:---|
| PS 16k | `ps-quadtree` | `/vicrepo/ps/terrain.data.vicrepo` | 局部区域 (0-16384)^2 |
| Globe | `blue-marble-global-geodetic` | `/vicrepo/globe/terrain.data.vicrepo` | 全球 |

---

## 4. 部署架构

```
客户端 (vic_ratman_nav3d / vic_cbdam_viewer)
    │
    ├── HTTP GET /vicrepo/{dataset}/terrain.data.vicrepo?i=X&j=Y&k=Z
    │   └── mod_vicrepo → Berkeley DB .data 文件 → raw bytes
    │
    └── HTTP GET /victms/1.0.0/{tilemap}/{level}/{x}/{y}.jpg
        └── mod_victms → 四叉树文件系统 → JPEG 瓦片
```

### 客户端 URL 配置

**cbdam_viewer:**
```bash
vic_cbdam_viewer \
  --elevation http://server/vicrepo/ps/terrain.data \
  http://server/victms/1.0.0/ps-quadtree
```

**vic_ratman_nav3d:**
通过 XML 配置文件中的 `<elevation url="..." />` 和 `<tms url="..." />` 元素指定。
