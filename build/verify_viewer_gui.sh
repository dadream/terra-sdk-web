#!/bin/bash
# Terraviz 可视化验证脚本 (支持 GUI)
# 用于启动旧版 Viewer 并生成用于 Wasm 对齐的 Ground Truth 日志

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

# 1. 配置 X11 转发 (参考 run_wsl_x410-1.sh)
export DISPLAY=:0
xhost +local:docker > /dev/null

echo "=========================================================="
echo "启动可视化验证环境..."
echo "数据集: 16k PS Terrain & Texture"
echo "验证规则: 强制限制 L <= 5，自动导出高度日志"
echo "日志文件: ground_truth_verification.log"
echo "=========================================================="

# 2. 运行容器
docker run -it --rm \
    --user $(id -u):$(id -g) \
    -v "${ROOT_DIR}:/wksp" \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    -e DISPLAY=$DISPLAY \
    -e PREFIX=/wksp/workspace_old/output \
    -e LD_LIBRARY_PATH=/wksp/workspace_old/output/lib:/wksp/workspace_old/output/lib64 \
    -w /wksp \
    qt-dev-env \
    /wksp/workspace_old/output/bin/vic_cbdam_viewer \
    --elevation /wksp/data/ps_16k_output/height_tol0 \
    --color /wksp/data/ps_16k_output/ps-quadtree

# 3. 恢复环境权限
xhost -local:docker > /dev/null

echo "=========================================================="
echo "验证结束。请检查项目根目录下的 ground_truth_verification.log"
echo "=========================================================="