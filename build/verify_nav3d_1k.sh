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

NAV3D_BIN=${NAV3D_BIN:-/wksp/workspace_old/output/bin/vic_ratman_nav3d}
NAV3D_CONFIG=${NAV3D_CONFIG:-/wksp/testdata/nav3d/1k/local_1k.xml}
NAV3D_GEORATMAN_DIR=${NAV3D_GEORATMAN_DIR:-/wksp/viewer_verify_output/nav3d/manual_georatman/}
NAV3D_GEORATMAN_TEMPLATE_DIR=${NAV3D_GEORATMAN_TEMPLATE_DIR:-"${ROOT_DIR}/testdata/nav3d/1k/georatman"}
NAV3D_GEORATMAN_HOST_DIR=

case "${NAV3D_GEORATMAN_DIR}" in
    /wksp/*)
        NAV3D_GEORATMAN_HOST_DIR="${ROOT_DIR}${NAV3D_GEORATMAN_DIR#/wksp}"
        mkdir -p "${NAV3D_GEORATMAN_HOST_DIR}"
        ;;
    *)
        echo "Warning: NAV3D_GEORATMAN_DIR is not under /wksp; the script cannot seed config.xml." >&2
        ;;
esac

if [ -n "${NAV3D_GEORATMAN_HOST_DIR}" ]; then
    if [ ! -d "${NAV3D_GEORATMAN_TEMPLATE_DIR}" ]; then
        echo "Missing GEORATMAN template directory: ${NAV3D_GEORATMAN_TEMPLATE_DIR}" >&2
        exit 1
    fi
    find "${NAV3D_GEORATMAN_HOST_DIR}" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    cp -a "${NAV3D_GEORATMAN_TEMPLATE_DIR}/." "${NAV3D_GEORATMAN_HOST_DIR}/"
fi

echo "=========================================================="
echo "Starting 1k nav3d manual verification..."
echo "Dataset: 1k PS Terrain & Texture"
echo "Config: ${NAV3D_CONFIG}"
echo "Nav3D: ${NAV3D_BIN}"
echo "GEORATMAN_DIR: ${NAV3D_GEORATMAN_DIR}"
echo "Expected terrain: /wksp/workspace_old/data/ps/terrain"
echo "Expected texture: /wksp/workspace_old/data/ps/texture/victms.xml"
echo "Close the nav3d window to finish this manual check."
echo "=========================================================="

docker run --rm \
    --user "$(id -u):$(id -g)" \
    --network host \
    -v "${ROOT_DIR}:/wksp" \
    -v "${X11_SOCKET_DIR}:/tmp/.X11-unix" \
    -e DISPLAY="$DISPLAY" \
    -e GEORATMAN_DIR="${NAV3D_GEORATMAN_DIR}" \
    -e PREFIX=/wksp/workspace_old/output \
    -e LD_LIBRARY_PATH=/wksp/workspace_old/output/lib:/wksp/workspace_old/output/lib64 \
    -w /wksp \
    qt-dev-env \
    "${NAV3D_BIN}" \
    --home_url "${NAV3D_CONFIG}"
nav3d_status=$?

if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "Nav3D manual verification finished with status ${nav3d_status}."
echo "=========================================================="
exit "${nav3d_status}"
