#!/bin/bash
# 在 Docker 容器中执行旧版项目的全量编译

# 获取当前项目根目录的绝对路径
ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

WORKSPACE_DIR=$(cd "${ROOT_DIR}/.." && pwd)

echo "正在启动 Docker 容器进行编译..."
echo "目标安装路径 (PREFIX): /wksp/output"
TERRA_SDK_REPO_DIR=${TERRA_SDK_REPO_DIR:-"${WORKSPACE_DIR}/terra-sdk"}

if [ ! -f "${TERRA_SDK_REPO_DIR}/CMakeLists.txt" ]; then
  echo "Missing terra-sdk monorepo: ${TERRA_SDK_REPO_DIR}" >&2
  exit 1
fi

# 确保主机上的 workspace_old 目录存在
mkdir -p "${ROOT_DIR}/workspace_old"

docker run --rm \
  -v "${ROOT_DIR}/workspace_old:/wksp" \
  -v "${TERRA_SDK_REPO_DIR}/spacelib:/wksp/src/spacelib" \
  -v "${TERRA_SDK_REPO_DIR}/ratman:/wksp/src/ratman" \
  -v "${ROOT_DIR}/build/build_all.sh:/wksp/build_all.sh" \
  -e PREFIX=/wksp/output \
  -w /wksp \
  qt-dev-env \
  ./build_all.sh