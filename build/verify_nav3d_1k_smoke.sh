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

TIMEOUT_SECONDS=${NAV3D_TIMEOUT_SECONDS:-45}
POST_LOAD_SECONDS=${NAV3D_POST_LOAD_SECONDS:-3}
LOG_FILE=${LOG_FILE:-"${ROOT_DIR}/viewer_verify_output/nav3d/nav3d_1k_smoke.log"}
EXIT_FILE=${EXIT_FILE:-"${LOG_FILE%.log}.exit"}
CONTAINER_NAME=${CONTAINER_NAME:-vic_ratman_nav3d_1k_smoke}
NAV3D_BIN=${NAV3D_BIN:-/wksp/workspace_old/output/bin/vic_ratman_nav3d}
NAV3D_CONFIG=${NAV3D_CONFIG:-/wksp/testdata/nav3d/1k/local_1k.xml}
NAV3D_GEORATMAN_DIR=${NAV3D_GEORATMAN_DIR:-"/wksp/viewer_verify_output/nav3d/georatman_${CONTAINER_NAME}/"}
NAV3D_GEORATMAN_TEMPLATE_DIR=${NAV3D_GEORATMAN_TEMPLATE_DIR:-"${ROOT_DIR}/testdata/nav3d/1k/georatman"}
LOCK_FILE=${LOCK_FILE:-"${ROOT_DIR}/viewer_verify_output/nav3d/nav3d_smoke.lock"}

mkdir -p "$(dirname "${LOG_FILE}")" "$(dirname "${LOCK_FILE}")"
rm -f "${LOG_FILE}" "${EXIT_FILE}"
NAV3D_GEORATMAN_HOST_DIR=
NAV3D_CAN_RESET_GEORATMAN_DIR=0
case "${NAV3D_GEORATMAN_DIR}" in
    /wksp/viewer_verify_output/nav3d/georatman_*)
        NAV3D_GEORATMAN_HOST_DIR="${ROOT_DIR}${NAV3D_GEORATMAN_DIR#/wksp}"
        NAV3D_CAN_RESET_GEORATMAN_DIR=1
        mkdir -p "${NAV3D_GEORATMAN_HOST_DIR}"
        ;;
    /wksp/*)
        NAV3D_GEORATMAN_HOST_DIR="${ROOT_DIR}${NAV3D_GEORATMAN_DIR#/wksp}"
        mkdir -p "${NAV3D_GEORATMAN_HOST_DIR}"
        ;;
esac

if command -v flock &>/dev/null; then
    exec 9>"${LOCK_FILE}"
    flock 9
else
    echo "Warning: flock not available; concurrent nav3d smoke runs may interfere." >&2
fi

echo "=========================================================="
echo "Starting 1k nav3d smoke verification..."
echo "Dataset: 1k PS Terrain & Texture"
echo "Config: ${NAV3D_CONFIG}"
echo "Nav3D: ${NAV3D_BIN}"
echo "GEORATMAN_DIR: ${NAV3D_GEORATMAN_DIR}"
echo "GEORATMAN template: ${NAV3D_GEORATMAN_TEMPLATE_DIR}"
echo "Exit file: ${EXIT_FILE}"
echo "Timeout: ${TIMEOUT_SECONDS}s"
echo "Post-load stability window: ${POST_LOAD_SECONDS}s"
echo "=========================================================="

if [ -n "${NAV3D_GEORATMAN_HOST_DIR}" ]; then
    if [ ! -d "${NAV3D_GEORATMAN_TEMPLATE_DIR}" ]; then
        echo "Missing GEORATMAN template directory: ${NAV3D_GEORATMAN_TEMPLATE_DIR}" >&2
        exit 1
    fi
    if [ "${NAV3D_CAN_RESET_GEORATMAN_DIR}" = "1" ]; then
        find "${NAV3D_GEORATMAN_HOST_DIR}" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    fi
    cp -a "${NAV3D_GEORATMAN_TEMPLATE_DIR}/." "${NAV3D_GEORATMAN_HOST_DIR}/"
else
    echo "Warning: NAV3D_GEORATMAN_DIR is not under /wksp; the script cannot seed config.xml." >&2
fi

has_failure_marker() {
    grep -Eq \
        "OpenGL not supported|Failed to open|Failed to read|Parse error|Error: config.xml|Segmentation fault|Aborted|qFatal" \
        "${LOG_FILE}"
}

has_terrain_load_markers() {
    grep -q "terrain.data open for reading" "${LOG_FILE}" && \
    grep -q "terrain.root open for reading" "${LOG_FILE}" && \
    grep -q "read root OK" "${LOG_FILE}"
}

has_texture_load_markers() {
    grep -q "successfully parsed tilemap_config" "${LOG_FILE}" && \
    grep -q "\[read_roots\] built_root_count=1 is_open=true" "${LOG_FILE}" && \
    grep -q "TMS BASE" "${LOG_FILE}"
}

has_required_load_markers() {
    has_terrain_load_markers && \
    has_texture_load_markers && \
    grep -q "=== BEGIN TERRAIN" "${LOG_FILE}" && \
    grep -q "START REAL RUN" "${LOG_FILE}"
}

container_is_running() {
    docker ps --format '{{.Names}}' | grep -qx "${CONTAINER_NAME}"
}

docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true

nav3d_status=1
nav3d_timed_out=1
ready_seen_at=-1
if docker run -d \
    --name "${CONTAINER_NAME}" \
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
    --home_url "${NAV3D_CONFIG}" > /dev/null; then

    for ((i=0; i<TIMEOUT_SECONDS; ++i)); do
        docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
        if has_failure_marker; then
            nav3d_timed_out=0
            break
        fi
        if has_required_load_markers; then
            if ! container_is_running; then
                nav3d_timed_out=0
                break
            fi
            if [ "${ready_seen_at}" -lt 0 ]; then
                ready_seen_at=${i}
            fi
            if (( i - ready_seen_at >= POST_LOAD_SECONDS )); then
                echo "Smoke check passed: nav3d loaded terrain repository, texture tilemap/root, and stayed in render loop."
                nav3d_status=0
                nav3d_timed_out=0
                break
            fi
        fi
        if ! container_is_running; then
            nav3d_timed_out=0
            break
        fi
        sleep 1
    done

    docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
    container_exit_code=$(docker inspect -f '{{.State.ExitCode}}' "${CONTAINER_NAME}" 2>/dev/null || true)
    if [ -n "${container_exit_code}" ]; then
        echo "Container exit code: ${container_exit_code}"
        if [ "${nav3d_status}" = "0" ] && [ "${container_exit_code}" != "0" ]; then
            echo "Nav3D exited unexpectedly after readiness markers." >> "${LOG_FILE}"
            nav3d_status=1
        fi
    fi
    if [ "${nav3d_timed_out}" = "1" ]; then
        echo "Nav3D smoke verification timed out." >> "${LOG_FILE}"
    fi
    cat "${LOG_FILE}"
    docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true
else
    nav3d_status=125
    echo "docker run failed for nav3d smoke verification." > "${LOG_FILE}"
    cat "${LOG_FILE}"
fi

echo "${nav3d_status}" > "${EXIT_FILE}"

if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

echo "=========================================================="
echo "Nav3D smoke verification finished."
echo "=========================================================="
exit "${nav3d_status}"
