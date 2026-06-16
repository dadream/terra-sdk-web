#!/bin/bash
# Terraviz 可视化验证脚本 (支持 GUI)
# 用于启动旧版 Viewer 并生成用于 Wasm 对齐的 Ground Truth 日志

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

# 1. 配置 X11 转发 (参考 run_wsl_x410-1.sh)
export DISPLAY=:0
X11_SOCKET_DIR=/tmp/.X11-unix
if [ -d /mnt/wslg/.X11-unix ]; then
    X11_SOCKET_DIR=/mnt/wslg/.X11-unix
fi
if command -v xhost &>/dev/null; then
    xhost +local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "启动可视化验证环境..."
echo "数据集: 16k PS Terrain & Texture"
echo "验证规则: 强制限制 L <= 5，自动导出高度日志"
echo "日志文件: ground_truth_verification.log"
echo "=========================================================="

# 2. 运行容器
docker run --rm \
    --user $(id -u):$(id -g) \
    --network host \
    -v "${ROOT_DIR}:/wksp" \
    -v "${X11_SOCKET_DIR}:/tmp/.X11-unix" \
    -e DISPLAY=$DISPLAY \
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
echo "验证结束。请检查项目根目录下的 ground_truth_verification.log"
echo "=========================================================="
