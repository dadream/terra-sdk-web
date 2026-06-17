#!/bin/bash
set -u

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
BASELINE_DIR=${BASELINE_DIR:-"${ROOT_DIR}/testdata/viewer_baseline/1k"}
OUTPUT_DIR=${OUTPUT_DIR:-"${ROOT_DIR}/viewer_verify_output/1k"}
TIMEOUT_SECONDS=${VIEWER_TIMEOUT_SECONDS:-60}
CONTAINER_NAME=${CONTAINER_NAME:-vic_cbdam_viewer_1k_interaction}
LOG_FILE="${OUTPUT_DIR}/viewer.log"
WINDOW_SIZE=${VIEWER_WINDOW_SIZE:-1280x720}

export DISPLAY=${DISPLAY:-:0}
X11_SOCKET_DIR=/tmp/.X11-unix
if [ -d /mnt/wslg/.X11-unix ]; then
    X11_SOCKET_DIR=/mnt/wslg/.X11-unix
fi

echo "=========================================================="
echo "Starting 1k viewer interaction verification..."
echo "Dataset: 1k PS Terrain & Texture"
echo "Baseline: ${BASELINE_DIR}"
echo "Output: ${OUTPUT_DIR}"
echo "Window: ${WINDOW_SIZE}"
echo "Timeout: ${TIMEOUT_SECONDS}s"
echo "=========================================================="

mkdir -p "${OUTPUT_DIR}"
rm -f "${OUTPUT_DIR}"/*.png "${OUTPUT_DIR}"/state_*.json \
      "${OUTPUT_DIR}/summary.json" "${OUTPUT_DIR}/normalized_log.json" \
      "${OUTPUT_DIR}/report.html" "${LOG_FILE}"

if command -v xhost &>/dev/null; then
    xhost +local:docker > /dev/null 2>&1 || true
fi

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
    /wksp/workspace_old/output/bin/vic_cbdam_viewer \
    --elevation /wksp/workspace_old/data/ps/terrain \
    --verify-script /wksp/testdata/viewer_baseline/1k/actions.txt \
    --verify-output-dir /wksp/viewer_verify_output/1k \
    --verify-exit \
    --verify-window-size "${WINDOW_SIZE}" \
    --verify-log-state \
    /wksp/workspace_old/data/ps/texture/victms.xml > /dev/null

viewer_status=124
for ((i=0; i<TIMEOUT_SECONDS; ++i)); do
    docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
    if ! docker ps --format '{{.Names}}' | grep -qx "${CONTAINER_NAME}"; then
        docker wait "${CONTAINER_NAME}" > "${OUTPUT_DIR}/viewer.exit" 2>/dev/null || true
        viewer_status=$(cat "${OUTPUT_DIR}/viewer.exit" 2>/dev/null || echo 1)
        break
    fi
    sleep 1
done

docker logs "${CONTAINER_NAME}" > "${LOG_FILE}" 2>&1 || true
if docker ps --format '{{.Names}}' | grep -qx "${CONTAINER_NAME}"; then
    echo "Viewer interaction verification timed out." >> "${LOG_FILE}"
    docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true
else
    docker rm -f "${CONTAINER_NAME}" > /dev/null 2>&1 || true
fi

python3 "${ROOT_DIR}/build/check_viewer_captures.py" \
    --output-dir "${OUTPUT_DIR}" \
    --baseline-dir "${BASELINE_DIR}" \
    --log-file "${LOG_FILE}" \
    --contract "${BASELINE_DIR}/log_contract.json"
check_status=$?

python3 "${ROOT_DIR}/build/render_viewer_baseline_report.py" \
    --baseline-dir "${BASELINE_DIR}" \
    --output-dir "${OUTPUT_DIR}" \
    --report "${OUTPUT_DIR}/report.html" \
    --embed-images
report_status=$?

if command -v xhost &>/dev/null; then
    xhost -local:docker > /dev/null 2>&1 || true
fi

if [ "${viewer_status}" != "0" ] || [ "${check_status}" != "0" ] || [ "${report_status}" != "0" ]; then
    tail -n 200 "${LOG_FILE}" || true
fi

echo "=========================================================="
echo "Viewer interaction verification finished."
echo "Report: ${OUTPUT_DIR}/report.html"
echo "=========================================================="

if [ "${viewer_status}" != "0" ]; then
    exit "${viewer_status}"
fi
if [ "${check_status}" != "0" ]; then
    exit "${check_status}"
fi
exit "${report_status}"
