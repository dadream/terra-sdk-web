#!/bin/bash
set -Eeuo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
GATE_CURRENT_STEP=""
GATE_EXECUTED_STEPS=()

RUN_CMAKE_BUILD=${RUN_CMAKE_BUILD:-1}
RUN_QMAKE_BUILD=${RUN_QMAKE_BUILD:-1}
RUN_ARTIFACT_CHECK=${RUN_ARTIFACT_CHECK:-1}
RUN_CMAKE_INSTALL_CHECK=${RUN_CMAKE_INSTALL_CHECK:-1}
RUN_SERVICE_VICTMS_SMOKE=${RUN_SERVICE_VICTMS_SMOKE:-1}
RUN_BUILDER_CLI_SMOKE=${RUN_BUILDER_CLI_SMOKE:-1}
RUN_BUILDER_1K_REBUILD=${RUN_BUILDER_1K_REBUILD:-1}
RUN_BUILDER_REBUILD_VIEWER_SMOKE=${RUN_BUILDER_REBUILD_VIEWER_SMOKE:-1}
RUN_VIEWER_SMOKE=${RUN_VIEWER_SMOKE:-1}
RUN_NAV3D_SMOKE=${RUN_NAV3D_SMOKE:-1}
RUN_VIEWER_INTERACTION=${RUN_VIEWER_INTERACTION:-1}

VIEWER_SMOKE_TIMEOUT_SECONDS=${VIEWER_SMOKE_TIMEOUT_SECONDS:-25}
NAV3D_SMOKE_TIMEOUT_SECONDS=${NAV3D_SMOKE_TIMEOUT_SECONDS:-45}
VIEWER_INTERACTION_TIMEOUT_SECONDS=${VIEWER_INTERACTION_TIMEOUT_SECONDS:-80}

CMAKE_VIEWER_BIN=${CMAKE_VIEWER_BIN:-/wksp/workspace_old/build/cmake/vic_cbdam_viewer}
CMAKE_NAV3D_BIN=${CMAKE_NAV3D_BIN:-/wksp/workspace_old/build/cmake/vic_ratman_nav3d}
CMAKE_VIEWER_INTERACTION_OUTPUT=${CMAKE_VIEWER_INTERACTION_OUTPUT:-"${ROOT_DIR}/viewer_verify_output/1k_cmake"}

should_run() {
    case "$1" in
        0|false|FALSE|no|NO)
            return 1
            ;;
        *)
            return 0
            ;;
    esac
}

run_step() {
    GATE_CURRENT_STEP="$*"
    GATE_EXECUTED_STEPS+=("$*")
    echo
    echo "=========================================================="
    echo "STEP: $*"
    echo "=========================================================="
    "$@"
}

on_error() {
    local status=$?
    echo
    echo "=========================================================="
    echo "CMake migration verification gate failed."
    echo "Exit status: ${status}"
    if [ -n "${GATE_CURRENT_STEP}" ]; then
        echo "Failed step: ${GATE_CURRENT_STEP}"
    fi
    echo "=========================================================="
    exit "${status}"
}

trap on_error ERR

echo "=========================================================="
echo "Starting CMake migration verification gate..."
echo "RUN_CMAKE_BUILD=${RUN_CMAKE_BUILD}"
echo "RUN_QMAKE_BUILD=${RUN_QMAKE_BUILD}"
echo "RUN_ARTIFACT_CHECK=${RUN_ARTIFACT_CHECK}"
echo "RUN_CMAKE_INSTALL_CHECK=${RUN_CMAKE_INSTALL_CHECK}"
echo "RUN_SERVICE_VICTMS_SMOKE=${RUN_SERVICE_VICTMS_SMOKE}"
echo "RUN_BUILDER_CLI_SMOKE=${RUN_BUILDER_CLI_SMOKE}"
echo "RUN_BUILDER_1K_REBUILD=${RUN_BUILDER_1K_REBUILD}"
echo "RUN_BUILDER_REBUILD_VIEWER_SMOKE=${RUN_BUILDER_REBUILD_VIEWER_SMOKE}"
echo "RUN_VIEWER_SMOKE=${RUN_VIEWER_SMOKE}"
echo "RUN_NAV3D_SMOKE=${RUN_NAV3D_SMOKE}"
echo "RUN_VIEWER_INTERACTION=${RUN_VIEWER_INTERACTION}"
echo "=========================================================="

cd "${ROOT_DIR}"

if should_run "${RUN_CMAKE_BUILD}"; then
    run_step bash build/build_cmake.sh
fi

if should_run "${RUN_QMAKE_BUILD}"; then
    run_step bash build/build.sh
fi

if should_run "${RUN_ARTIFACT_CHECK}"; then
    run_step bash build/check_cmake_artifacts.sh
fi

if should_run ${RUN_CMAKE_INSTALL_CHECK}; then
    run_step bash build/check_cmake_install_artifacts.sh
fi

if should_run ${RUN_SERVICE_VICTMS_SMOKE}; then
    run_step bash build/verify_service_victms_cmake_smoke.sh
fi

if should_run "${RUN_BUILDER_CLI_SMOKE}"; then
    run_step bash build/verify_builder_cli_smoke.sh
fi

if should_run "${RUN_BUILDER_1K_REBUILD}"; then
    run_step bash build/verify_builder_1k_rebuild.sh
fi

if should_run "${RUN_BUILDER_REBUILD_VIEWER_SMOKE}"; then
    run_step bash build/verify_builder_1k_rebuild_viewer_smoke.sh
fi

if should_run "${RUN_VIEWER_SMOKE}"; then
    run_step env \
        VIEWER_TIMEOUT_SECONDS="${VIEWER_SMOKE_TIMEOUT_SECONDS}" \
        LOG_FILE=viewer_1k_smoke.log \
        CONTAINER_NAME=vic_cbdam_viewer_1k_smoke \
        bash build/verify_viewer_1k_smoke.sh

    run_step env \
        VIEWER_BIN="${CMAKE_VIEWER_BIN}" \
        VIEWER_TIMEOUT_SECONDS="${VIEWER_SMOKE_TIMEOUT_SECONDS}" \
        LOG_FILE=viewer_1k_cmake_smoke.log \
        CONTAINER_NAME=vic_cbdam_viewer_1k_cmake_smoke \
        bash build/verify_viewer_1k_smoke.sh
fi

if should_run "${RUN_NAV3D_SMOKE}"; then
    run_step env \
        NAV3D_TIMEOUT_SECONDS="${NAV3D_SMOKE_TIMEOUT_SECONDS}" \
        LOG_FILE=viewer_verify_output/nav3d/nav3d_1k_smoke.log \
        CONTAINER_NAME=vic_ratman_nav3d_1k_smoke \
        bash build/verify_nav3d_1k_smoke.sh

    run_step env \
        NAV3D_BIN="${CMAKE_NAV3D_BIN}" \
        NAV3D_TIMEOUT_SECONDS="${NAV3D_SMOKE_TIMEOUT_SECONDS}" \
        LOG_FILE=viewer_verify_output/nav3d/nav3d_1k_cmake_smoke.log \
        CONTAINER_NAME=vic_ratman_nav3d_1k_cmake_smoke \
        bash build/verify_nav3d_1k_smoke.sh
fi

if should_run "${RUN_VIEWER_INTERACTION}"; then
    run_step env \
        VIEWER_TIMEOUT_SECONDS="${VIEWER_INTERACTION_TIMEOUT_SECONDS}" \
        CONTAINER_NAME=vic_cbdam_viewer_1k_interaction \
        bash build/verify_viewer_1k_interaction.sh

    run_step env \
        VIEWER_BIN="${CMAKE_VIEWER_BIN}" \
        VIEWER_TIMEOUT_SECONDS="${VIEWER_INTERACTION_TIMEOUT_SECONDS}" \
        OUTPUT_DIR="${CMAKE_VIEWER_INTERACTION_OUTPUT}" \
        CONTAINER_NAME=vic_cbdam_viewer_1k_cmake_interaction \
        bash build/verify_viewer_1k_interaction.sh
fi

echo
echo "=========================================================="
echo "CMake migration verification gate passed."
echo "Executed steps:"
if [ "${#GATE_EXECUTED_STEPS[@]}" -eq 0 ]; then
    echo "  (none)"
else
    for step in "${GATE_EXECUTED_STEPS[@]}"; do
        echo "  - ${step}"
    done
fi
echo "=========================================================="
