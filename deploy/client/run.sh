#!/bin/bash
# 客户端启动脚本 — 使用 qt-dev-env 镜像运行 Terraviz 查看器
# 用法:
#   ./run.sh viewer ps [server_host]    # 启动 cbdam_viewer，加载 PS 数据集
#   ./run.sh viewer globe [server_host]  # 启动 cbdam_viewer，加载 Globe 数据集
#   ./run.sh nav3d [server_host]        # 启动 nav3d 3D 导航器
#   ./run.sh shell                       # 进入容器 shell

set -e

APP="${1:-viewer}"
DATASET="${2:-ps}"
SERVER_HOST="${3:-localhost}"
SERVER_PORT="${4:-80}"

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
WS_OLD="${ROOT_DIR}/workspace_old"
DATA_DIR="${ROOT_DIR}/data"

# X11 配置 (参考 verify_viewer_gui.sh)
export DISPLAY=:0
xhost +local:docker > /dev/null 2>&1 || true

cleanup_x11() {
    xhost -local:docker > /dev/null 2>&1 || true
}
trap cleanup_x11 EXIT

DOCKER_OPTS=(
    --rm
    --user "$(id -u):$(id -g)"
    --network host
    -e DISPLAY="$DISPLAY"
    -v /tmp/.X11-unix:/tmp/.X11-unix
    -v "${WS_OLD}:/wksp"
    -v "${DATA_DIR}:/data:ro"
    qt-dev-env
)

case "$APP" in
    viewer)
        BIN="/wksp/output/bin/vic_cbdam_viewer"
        case "$DATASET" in
            ps)
                ELEVATION="http://${SERVER_HOST}:${SERVER_PORT}/vicrepo/ps/terrain"
                TMS_URL="http://${SERVER_HOST}:${SERVER_PORT}/victms/1.0.0/ps-quadtree/"
                ;;
            globe)
                ELEVATION="http://${SERVER_HOST}:${SERVER_PORT}/vicrepo/globe/terrain"
                TMS_URL="http://${SERVER_HOST}:${SERVER_PORT}/victms/1.0.0/blue-marble-global-geodetic/"
                ;;
            *)
                echo "Unknown dataset: $DATASET (use ps or globe)"
                exit 1
                ;;
        esac
        echo "=== Terraviz CBDAM Viewer (network mode) ==="
        echo "  Elevation: ${ELEVATION}"
        echo "  Texture:   ${TMS_URL}"
        echo ""
        exec docker run "${DOCKER_OPTS[@]}" \
            "${BIN}" --elevation "${ELEVATION}" "${TMS_URL}"
        ;;
    nav3d)
        echo "=== Terraviz Nav3D ==="
        echo "  Server: ${SERVER_HOST}:${SERVER_PORT}"
        exec docker run "${DOCKER_OPTS[@]}" \
            /wksp/output/bin/vic_ratman_nav3d
        ;;
    shell)
        exec docker run "${DOCKER_OPTS[@]}" bash
        ;;
    *)
        echo "Usage: $0 {viewer|nav3d|shell} [ps|globe] [server_host]"
        exit 1
        ;;
esac
