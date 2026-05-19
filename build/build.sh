#!/bin/bash
# 在 Docker 容器中执行旧版项目的全量编译

# 获取当前项目根目录的绝对路径
ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

echo "正在启动 Docker 容器进行编译..."
echo "目标安装路径 (PREFIX): /wksp/output"

docker run --rm \
  -v "${ROOT_DIR}/workspace_old:/wksp" \
  -e PREFIX=/wksp/output \
  -w /wksp \
  qt-dev-env \
  ./build_all.sh