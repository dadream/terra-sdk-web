#!/bin/bash

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)

export DISPLAY=${DISPLAY:-:0}
X11_SOCKET_DIR=/tmp/.X11-unix
if [ -d /mnt/wslg/.X11-unix ]; then
    X11_SOCKET_DIR=/mnt/wslg/.X11-unix
fi

if command -v xhost &>/dev/null; then
    xhost +local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "Starting 1k viewer manual verification..."
echo "Dataset: 1k PS Terrain & Texture"
echo "Elevation: /wksp/workspace_old/data/ps/terrain"
echo "Texture: /wksp/workspace_old/data/ps/texture/victms.xml"
echo "=========================================================="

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
    --elevation /wksp/workspace_old/data/ps/terrain \
    /wksp/workspace_old/data/ps/texture/victms.xml

if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "Viewer manual verification finished."
echo "=========================================================="
