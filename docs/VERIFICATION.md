# 验证方案

## 1. 服务端验证

### 快速验证

```bash
# 1. 构建并启动服务端
docker build -t terraviz-server deploy/server/
docker run -d --name terraviz-server \
    -v $(pwd)/data:/var/www/data \
    -p 8080:80 \
    terraviz-server

# 2. 运行自动验证脚本
deploy/verify_server.sh localhost 8080
```

### 验证项说明

验证脚本 `deploy/verify_server.sh` 覆盖了 11 个检查点，分为两组：

**mod_vicrepo（5 项）**

| # | 检查点 | 请求 | 预期 |
|:---|:---|:---|:---|
| 1 | 健康检查 (ps) | `GET /vicrepo/ps/terrain.vicrepo?check=1` | 200, "mod_vicrepo installed" |
| 2 | 健康检查 (globe) | `GET /vicrepo/globe/terrain.vicrepo?check=1` | 200, "mod_vicrepo installed" |
| 3 | 调试信息 | `GET /vicrepo/ps/terrain.vicrepo?debug=1` | 200, HTML 调试页面 |
| 4 | 地形瓦片 (ps) | `GET /vicrepo/ps/terrain.data.vicrepo?i=0&j=0&k=0` | 200, raw bytes |
| 5 | 地形瓦片 (globe) | `GET /vicrepo/globe/terrain.data.vicrepo?i=0&j=0&k=0` | 200, raw bytes |

**mod_victms（6 项）**

| # | 检查点 | 请求 | 预期 |
|:---|:---|:---|:---|
| 6 | TMS 根资源 | `GET /victms/` | 200, XML |
| 7 | TMS 服务资源 | `GET /victms/1.0.0/` | 200, XML（列出所有 tilemap） |
| 8 | tilemap 元数据 (ps) | `GET /victms/1.0.0/ps-quadtree/` | 200, XML |
| 9 | tilemap 元数据 (globe) | `GET /victms/1.0.0/blue-marble-global-geodetic/` | 200, XML |
| 10 | 纹理瓦片 (ps L0) | `GET /victms/1.0.0/ps-quadtree/0/0/0.jpg` | 200, image/jpeg |
| 11 | 纹理瓦片 (globe L0) | `GET /victms/1.0.0/blue-marble-global-geodetic/0/0/0.jpg` | 200, image/jpeg |

### 手动验证常用命令

```bash
# 确认模块加载
curl -s http://localhost:8080/vicrepo/ps/terrain.vicrepo?check=1

# 查看 TMS 服务元数据
curl -s -L http://localhost:8080/victms/1.0.0/

# 下载一张测试瓦片
curl -s -L -o tile.jpg http://localhost:8080/victms/1.0.0/ps-quadtree/0/0/0.jpg
file tile.jpg  # 应输出: JPEG image data, 256x256

# 获取地形瓦片数据
curl -s -o /dev/null -w "%{http_code} %{size_download} bytes\n" \
    "http://localhost:8080/vicrepo/ps/terrain.data.vicrepo?i=0&j=0&k=0"

# 查看服务端日志
docker logs terraviz-server
```

### 无头环境验证（无需 X11）

在不支持 GUI 的环境下，可以用 `offscreen` 模式测试客户端网络连接：

```bash
timeout 10 docker run --rm --network host \
    -e QT_QPA_PLATFORM=offscreen \
    -v $(pwd)/workspace_old:/wksp \
    qt-dev-env \
    /wksp/output/bin/vic_cbdam_viewer \
    --elevation "http://127.0.0.1:8080/vicrepo/ps/terrain" \
    "http://127.0.0.1:8080/victms/1.0.0/ps-quadtree"
```

预期输出应包含 `starting program` 和网络连接尝试日志。如看到 `unable to open ... for reading parameters` 则说明网络请求已发出但服务未达。

### 清理

```bash
docker rm -f terraviz-server
```

---

## 2. 客户端验证

### 前提条件

- 宿主机需安装 X11 显示服务（Xorg / X410 / VcXsrv 等）
- 已有 `qt-dev-env` Docker 镜像

### 启动查看器（网络模式）

```bash
# 先确保服务端已启动
docker run -d --name terraviz-server \
    -v $(pwd)/data:/var/www/data \
    -p 80:80 \
    terraviz-server

# 使用 deploy/client/run.sh 启动查看器
deploy/client/run.sh viewer ps localhost 80
deploy/client/run.sh viewer globe localhost 80
```

### 启动 Nav3D 导航器

```bash
deploy/client/run.sh nav3d localhost
```

### 验证步骤

**查看器启动验证：**
1. OpenGL 窗口弹出，未发生段错误或库加载错误
2. 标准输出无 `unable to connect` 或 `Could not connect to dataset` 错误
3. 地形模型应逐渐加载显示（从粗糙到精细的多分辨率细化）

**网络连接验证：**
1. 查看器日志中应出现 `Creating service for: http://...`（表明正在建立 HTTP 连接）
2. 不应出现 `Failed to connect` 或 `Connection refused`
3. 地形和纹理数据从服务器逐步加载，而不是报 `unable to open file`

**故障排查：**

| 症状 | 可能原因 | 检查方法 |
|:---|:---|:---|
| `cannot connect to X server` | X11 转发未配置 | `echo $DISPLAY` |
| `unable to open ... for reading parameters` | 服务端未启动或 URL 不对 | `curl` 测试服务端点 |
| `Could not connect to dataset` | `.data` 文件路径不对 | 检查容器内 `/var/www/data/ps/` 目录 |
| 窗口显示但无地形 | 纹理/高程 URL 中有拼写错误 | 检查 `run.sh` 中的 URL |
| Qt 库加载失败 | qt-dev-env 镜像未构建 | `docker images qt-dev-env` |

### 进入容器调试

```bash
deploy/client/run.sh shell
# 进入容器后：
#   /wksp/output/bin/vic_cbdam_viewer --help
#   ls /wksp/output/bin/
#   ldd /wksp/output/bin/vic_cbdam_viewer
```
