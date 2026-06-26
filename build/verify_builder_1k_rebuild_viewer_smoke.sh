#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
OUTPUT_SUBDIR=${OUTPUT_SUBDIR:-viewer_verify_output/builders/1k_rebuild_viewer}
REBUILD_OUTPUT_SUBDIR=${REBUILD_OUTPUT_SUBDIR:-viewer_verify_output/builders/1k_rebuild_for_viewer}
OUTPUT_DIR="${ROOT_DIR}/${OUTPUT_SUBDIR}"

VIEWER_TIMEOUT_SECONDS=${VIEWER_TIMEOUT_SECONDS:-25}
QMAKE_VIEWER_BIN=${QMAKE_VIEWER_BIN:-/wksp/workspace_old/output/bin/vic_cbdam_viewer}
CMAKE_VIEWER_BIN=${CMAKE_VIEWER_BIN:-/wksp/workspace_old/build/cmake/vic_cbdam_viewer}

mkdir -p "${OUTPUT_DIR}"

echo "=========================================================="
echo "Starting builder rebuild viewer smoke verification..."
echo "Rebuild output: ${ROOT_DIR}/${REBUILD_OUTPUT_SUBDIR}"
echo "Smoke output: ${OUTPUT_DIR}"
echo "Timeout: ${VIEWER_TIMEOUT_SECONDS}s"
echo "=========================================================="

OUTPUT_SUBDIR="${REBUILD_OUTPUT_SUBDIR}" \
    bash "${ROOT_DIR}/build/verify_builder_1k_rebuild.sh"

RUN_DIR_FILE="${ROOT_DIR}/${REBUILD_OUTPUT_SUBDIR}/latest_run.txt"
if [ ! -s "${RUN_DIR_FILE}" ]; then
    echo "Missing builder rebuild run marker: ${RUN_DIR_FILE}" >&2
    exit 1
fi

RUN_DIR=$(cat "${RUN_DIR_FILE}")
EXPECTED_PREFIX="${ROOT_DIR}/${REBUILD_OUTPUT_SUBDIR}/run."
case "${RUN_DIR}" in
    "${EXPECTED_PREFIX}"*)
        ;;
    *)
        echo "Unexpected builder rebuild run directory: ${RUN_DIR}" >&2
        echo "Expected prefix: ${EXPECTED_PREFIX}" >&2
        exit 1
        ;;
esac

RUN_NAME=$(basename "${RUN_DIR}")
DOCKER_RUN_DIR="/wksp/${REBUILD_OUTPUT_SUBDIR}/${RUN_NAME}"

echo "Using rebuilt dataset: ${RUN_DIR}"

env \
    VIEWER_BIN="${QMAKE_VIEWER_BIN}" \
    VIEWER_ELEVATION_PATH="${DOCKER_RUN_DIR}/qmake/terrain" \
    VIEWER_TEXTURE_PATH="${DOCKER_RUN_DIR}/qmake/texture/victms.xml" \
    VIEWER_TIMEOUT_SECONDS="${VIEWER_TIMEOUT_SECONDS}" \
    LOG_FILE="${OUTPUT_DIR}/viewer_qmake_rebuild_smoke.log" \
    CONTAINER_NAME=vic_cbdam_viewer_qmake_builder_rebuild_smoke \
    bash "${ROOT_DIR}/build/verify_viewer_1k_smoke.sh"

env \
    VIEWER_BIN="${CMAKE_VIEWER_BIN}" \
    VIEWER_ELEVATION_PATH="${DOCKER_RUN_DIR}/cmake/terrain" \
    VIEWER_TEXTURE_PATH="${DOCKER_RUN_DIR}/cmake/texture/victms.xml" \
    VIEWER_TIMEOUT_SECONDS="${VIEWER_TIMEOUT_SECONDS}" \
    LOG_FILE="${OUTPUT_DIR}/viewer_cmake_rebuild_smoke.log" \
    CONTAINER_NAME=vic_cbdam_viewer_cmake_builder_rebuild_smoke \
    bash "${ROOT_DIR}/build/verify_viewer_1k_smoke.sh"

echo "Builder rebuild viewer smoke passed: qmake and CMake viewer loaded rebuilt outputs."
