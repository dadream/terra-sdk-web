#!/bin/bash
set -u

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

export DISPLAY=${DISPLAY:-:0}
X11_SOCKET_DIR=/tmp/.X11-unix
if [ -d /mnt/wslg/.X11-unix ]; then
    X11_SOCKET_DIR=/mnt/wslg/.X11-unix
fi
if command -v xhost &>/dev/null; then
    xhost +local:docker > /dev/null 2>&1 || true
fi

TIMEOUT_SECONDS=${VIEWER_TIMEOUT_SECONDS:-25}
LOG_FILE=${LOG_FILE:-"${ROOT_DIR}/viewer_1k_smoke.log"}
CONTAINER_NAME=${CONTAINER_NAME:-vic_cbdam_viewer_1k_smoke}
VIEWER_BIN=${VIEWER_BIN:-/wksp/workspace_old/output/bin/vic_cbdam_viewer}

echo "=========================================================="
echo "Starting 1k viewer smoke verification..."
echo "Dataset: 1k PS Terrain & Texture"
echo "Elevation: /wksp/workspace_old/data/ps/terrain"
echo "Texture: /wksp/workspace_old/data/ps/texture/victms.xml"
echo "Viewer: ${VIEWER_BIN}"
echo "Timeout: ${TIMEOUT_SECONDS}s"
echo "=========================================================="

docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true

docker run -d \
    --name "${CONTAINER_NAME}" \
    --user "$(id -u):$(id -g)" \
    --network host \
    -v "${ROOT_DIR}:/wksp" \
    -v "${X11_SOCKET_DIR}:/tmp/.X11-unix" \
    -e DISPLAY="$DISPLAY" \
    -e PREFIX=/wksp/workspace_old/output \
    -e LD_LIBRARY_PATH=/wksp/workspace_old/output/lib:/wksp/workspace_old/output/lib64 \
    -w /wksp \
    qt-dev-env \
    "${VIEWER_BIN}" \
    --elevation /wksp/workspace_old/data/ps/terrain \
    /wksp/workspace_old/data/ps/texture/victms.xml > /dev/null

viewer_status=1
for ((i=0; i<TIMEOUT_SECONDS; ++i)); do
    docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
    if grep -q "connected to texture layer /wksp/workspace_old/data/ps/texture/victms.xml" "${LOG_FILE}" && \
       grep -q "initialize GL" "${LOG_FILE}"; then
        echo "Smoke check passed: texture layer connected and OpenGL initialized."
        viewer_status=0
        break
    fi
    if ! docker ps --format '{{.Names}}' | grep -qx "${CONTAINER_NAME}"; then
        break
    fi
    sleep 1
done

docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
cat "${LOG_FILE}"
docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true

if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "Viewer smoke verification finished."
echo "=========================================================="
exit "${viewer_status}"
