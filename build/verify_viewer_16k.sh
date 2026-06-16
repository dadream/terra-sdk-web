#!/bin/bash
# Terraviz 16k 数据集本地 GUI 可视化验证脚本
# 运行环境：主机（需支持 X11 转发）

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

# 1. 配置 X11 转发权限
export DISPLAY=${DISPLAY:-:0}
X11_SOCKET_DIR=/tmp/.X11-unix
if [ -d /mnt/wslg/.X11-unix ]; then
    X11_SOCKET_DIR=/mnt/wslg/.X11-unix
fi
if command -v xhost &>/dev/null; then
    xhost +local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "启动 16k 数据集本地 GUI 可视化验证..."
echo "数据集: 16k PS Terrain & Texture"
echo "高程数据: /wksp/workspace_old/data/ps_16k_output/height_tol0"
echo "纹理数据: /wksp/workspace_old/data/ps_16k_output/ps-quadtree/victms.xml"
echo "=========================================================="

# 2. 运行容器启动 GUI 查看器
docker run --rm \
    --user "$(id -u):$(id -g)" \
    --network host \
    -v "${ROOT_DIR}:/wksp" \
    -v "${X11_SOCKET_DIR}:/tmp/.X11-unix" \
    -e DISPLAY="$DISPLAY" \
    -e PREFIX=/wksp/workspace_old/output \
    -e LD_LIBRARY_PATH=/wksp/workspace_old/output/lib:/wksp/workspace_old/output/lib64 \
    -w /wksp \
    qt-dev-env \
    /wksp/workspace_old/output/bin/vic_cbdam_viewer \
    --elevation /wksp/workspace_old/data/ps_16k_output/height_tol0 \
    /wksp/workspace_old/data/ps_16k_output/ps-quadtree/victms.xml

# 3. 恢复环境权限
if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "验证结束。"
echo "=========================================================="
