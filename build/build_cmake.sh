#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
WORKSPACE_DIR=$(cd "${ROOT_DIR}/.." && pwd)

echo "Starting Docker CMake migration smoke build..."
echo "Source root: ${WORKSPACE_DIR}"
echo "Install prefix: /wksp/output"

mkdir -p "${ROOT_DIR}/workspace_old"

docker run --rm \
  -v "${ROOT_DIR}:/workspace" \
  -v "${ROOT_DIR}/workspace_old:/wksp" \
  -v "${WORKSPACE_DIR}/spacelib:/wksp/src/spacelib" \
  -v "${WORKSPACE_DIR}/ratman:/wksp/src/ratman" \
  -e PREFIX=/wksp/output \
  -w /workspace \
  qt-dev-env \
  bash -lc '
    set -euo pipefail
    cmake -S /wksp/src/spacelib -B /wksp/build/sl \
      -DCMAKE_BUILD_TYPE=Release \
      -DSL_TEST=OFF \
      -DSL_DOC=OFF
    cmake --build /wksp/build/sl --target sl --clean-first
    cmake -S /workspace -B /wksp/build/cmake \
      -DCMAKE_BUILD_TYPE=Release \
      -DCMAKE_INSTALL_PREFIX=/wksp/output \
      -DTERRA_SDK_SOURCE_ROOT=/wksp/src \
      -DTERRA_SDK_SL_INCLUDE_DIR=/wksp/src/spacelib/src \
      -DTERRA_SDK_SL_LIBRARY=/wksp/build/sl/src/sl/libsl.a
    cmake --build /wksp/build/cmake --target terra_sdk_cmake_smoke --clean-first
    cd /wksp/build/cmake
    EXPECTED_CTESTS=(
      terra_sdk_base_math_xml_smoke
      terra_sdk_base_img_smoke
      terra_sdk_base_curlstream_smoke
      terra_sdk_base_qxml_smoke
      terra_sdk_base_fetcher_smoke
      terra_sdk_base_persistent_smoke
      terra_sdk_base_mpi_smoke
      terra_sdk_base_gl_smoke
      terra_sdk_geo_tilemap_smoke
      terra_sdk_geo_victms_smoke
      terra_sdk_geo_srs_smoke
      terra_sdk_geo_builder_smoke
      terra_sdk_vfs_repository_smoke
      terra_sdk_cbdam_geo_smoke
      terra_sdk_cbdam_repository_smoke
      terra_sdk_ratman_core_smoke
    )
    for expected_ctest in "${EXPECTED_CTESTS[@]}"; do
      if ! ctest -N -R "^${expected_ctest}$" | grep -Eq "Test #[0-9]+: ${expected_ctest}$"; then
        echo "Missing expected CTest: ${expected_ctest}" >&2
        exit 1
      fi
    done
    CTEST_MATCH_COUNT=$(ctest -N -R "terra_sdk_.*_smoke" | awk "/Total Tests:/ {print \$3}")
    if [ "${CTEST_MATCH_COUNT}" != "${#EXPECTED_CTESTS[@]}" ]; then
      echo "Expected ${#EXPECTED_CTESTS[@]} matching CTests for terra_sdk_*_smoke, found ${CTEST_MATCH_COUNT:-0}" >&2
      exit 1
    fi
    ctest --output-on-failure -R "terra_sdk_.*_smoke"
  '
