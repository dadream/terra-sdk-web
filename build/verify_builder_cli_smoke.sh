#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
OUTPUT_SUBDIR=${OUTPUT_SUBDIR:-viewer_verify_output/builders}
OUTPUT_DIR="${ROOT_DIR}/${OUTPUT_SUBDIR}"

QMAKE_GEO_BUILDER_BIN=${QMAKE_GEO_BUILDER_BIN:-/wksp/output/bin/vic_geo_raster_quadtree_builder}
CMAKE_GEO_BUILDER_BIN=${CMAKE_GEO_BUILDER_BIN:-/wksp/build/cmake/vic_geo_raster_quadtree_builder}
QMAKE_CBDAM_BUILDER_BIN=${QMAKE_CBDAM_BUILDER_BIN:-/wksp/output/bin/vic_cbdam_mpi_builder}
CMAKE_CBDAM_BUILDER_BIN=${CMAKE_CBDAM_BUILDER_BIN:-/wksp/build/cmake/vic_cbdam_mpi_builder}

mkdir -p "${OUTPUT_DIR}"

echo "=========================================================="
echo "Starting builder CLI smoke verification..."
echo "Output directory: ${OUTPUT_DIR}"
echo "=========================================================="

docker run --rm \
  -v "${ROOT_DIR}:/workspace" \
  -v "${ROOT_DIR}/workspace_old:/wksp" \
  -e PREFIX=/wksp/output \
  -e LD_LIBRARY_PATH=/wksp/output/lib:/wksp/output/lib64 \
  -e BUILDER_OUTPUT_DIR="/workspace/${OUTPUT_SUBDIR}" \
  -e QMAKE_GEO_BUILDER_BIN="${QMAKE_GEO_BUILDER_BIN}" \
  -e CMAKE_GEO_BUILDER_BIN="${CMAKE_GEO_BUILDER_BIN}" \
  -e QMAKE_CBDAM_BUILDER_BIN="${QMAKE_CBDAM_BUILDER_BIN}" \
  -e CMAKE_CBDAM_BUILDER_BIN="${CMAKE_CBDAM_BUILDER_BIN}" \
  -w /workspace \
  qt-dev-env \
  bash -lc '
    set -euo pipefail

    check_noarg() {
      local label=$1
      local bin=$2
      local expected_status=$3
      local expected_pattern=$4
      local log_file="${BUILDER_OUTPUT_DIR}/${label}.log"
      local exit_file="${BUILDER_OUTPUT_DIR}/${label}.exit"

      if [ ! -x "${bin}" ]; then
        echo "Missing executable ${bin}" >&2
        return 1
      fi

      set +e
      "${bin}" > "${log_file}" 2>&1
      local status=$?
      set -e
      echo "${status}" > "${exit_file}"

      if [ "${status}" != "${expected_status}" ]; then
        echo "${label}: expected exit ${expected_status}, got ${status}" >&2
        cat "${log_file}" >&2
        return 1
      fi
      if ! grep -q "${expected_pattern}" "${log_file}"; then
        echo "${label}: expected log marker not found: ${expected_pattern}" >&2
        cat "${log_file}" >&2
        return 1
      fi
      echo "${label}: exit ${status}, marker matched: ${expected_pattern}"
    }

    check_noarg qmake_geo_builder "${QMAKE_GEO_BUILDER_BIN}" 1 "Select --create or --update"
    check_noarg cmake_geo_builder "${CMAKE_GEO_BUILDER_BIN}" 1 "Select --create or --update"
    check_noarg qmake_cbdam_mpi_builder "${QMAKE_CBDAM_BUILDER_BIN}" 2 "Missing input file name"
    check_noarg cmake_cbdam_mpi_builder "${CMAKE_CBDAM_BUILDER_BIN}" 2 "Missing input file name"
  '

echo "Builder CLI smoke passed: qmake and CMake builder argument handling matched."
