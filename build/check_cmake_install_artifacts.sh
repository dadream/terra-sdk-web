#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
WORKSPACE_DIR=$(cd "${ROOT_DIR}/.." && pwd)

TERRA_SDK_REPO_DIR=${TERRA_SDK_REPO_DIR:-"${WORKSPACE_DIR}/terra-sdk"}

if [ ! -f "${TERRA_SDK_REPO_DIR}/CMakeLists.txt" ]; then
  echo "Missing terra-sdk monorepo: ${TERRA_SDK_REPO_DIR}" >&2
  exit 1
fi
ARTIFACT_MANIFEST=${ARTIFACT_MANIFEST:-"${ROOT_DIR}/build/cmake_artifacts.tsv"}
INSTALL_STAGE=${INSTALL_STAGE:-"${ROOT_DIR}/viewer_verify_output/cmake_install_stage"}
STAGED_PREFIX_RELATIVE="wksp/output"

QMAKE_LIB_DIR=${QMAKE_LIB_DIR:-"${ROOT_DIR}/workspace_old/output/lib64"}
QMAKE_SL_LIB=${QMAKE_SL_LIB:-"${ROOT_DIR}/workspace_old/output/lib/libsl.a"}
QMAKE_BIN_DIR=${QMAKE_BIN_DIR:-"${ROOT_DIR}/workspace_old/output/bin"}

mkdir -p "$(dirname "${INSTALL_STAGE}")"
INSTALL_STAGE_ABS=$(realpath -m "${INSTALL_STAGE}")
OUTPUT_ROOT_ABS=$(realpath -m "${ROOT_DIR}/viewer_verify_output")

case "${INSTALL_STAGE_ABS}" in
  "${OUTPUT_ROOT_ABS}"/*)
    ;;
  *)
    echo "Refusing to use install stage outside viewer_verify_output: ${INSTALL_STAGE_ABS}" >&2
    exit 1
    ;;
esac

DOCKER_INSTALL_STAGE="/workspace${INSTALL_STAGE_ABS#"${ROOT_DIR}"}"
STAGED_PREFIX="${INSTALL_STAGE_ABS}/${STAGED_PREFIX_RELATIVE}"
STAGED_LIB_DIR="${STAGED_PREFIX}/lib64"
STAGED_BIN_DIR="${STAGED_PREFIX}/bin"

echo "Checking staged CMake install artifacts..."
echo "Artifact manifest: ${ARTIFACT_MANIFEST}"
echo "Install stage: ${INSTALL_STAGE_ABS}"
echo "Staged prefix: ${STAGED_PREFIX}"
echo "qmake libs: ${QMAKE_LIB_DIR}"
echo "qmake bins: ${QMAKE_BIN_DIR}"

if [ ! -f "${ARTIFACT_MANIFEST}" ]; then
  echo "MISSING artifact manifest: ${ARTIFACT_MANIFEST}"
  exit 1
fi

rm -rf "${INSTALL_STAGE_ABS}"
mkdir -p "${INSTALL_STAGE_ABS}"

docker run --rm \
  -v "${ROOT_DIR}:/workspace" \
  -v "${ROOT_DIR}/workspace_old:/wksp" \
  -v "${TERRA_SDK_REPO_DIR}:/wksp/src/terra-sdk" \
  -e CMAKE_INSTALL_STAGE="${DOCKER_INSTALL_STAGE}" \
  -w /workspace \
  qt-dev-env \
  bash -lc '
    set -euo pipefail
    test -f /wksp/build/cmake/cmake_install.cmake
    DESTDIR="${CMAKE_INSTALL_STAGE}" cmake --install /wksp/build/cmake
  '

missing=0

check_file() {
  local label=$1
  local path=$2

  if [ ! -f "${path}" ]; then
    echo "MISSING ${label}: ${path}"
    missing=1
    return
  fi

  if [ ! -s "${path}" ]; then
    echo "EMPTY ${label}: ${path}"
    missing=1
    return
  fi

  echo "OK ${label}: ${path}"
}

check_executable() {
  local label=$1
  local path=$2

  check_file "${label}" "${path}"
  if [ ! -x "${path}" ]; then
    echo "NOT EXECUTABLE ${label}: ${path}"
    missing=1
  fi
}

check_manifest_entry() {
  local kind=$1
  local artifact=$2
  local legacy=$3
  local mode=$4
  local staged_path=
  local legacy_path=

  case "${kind}" in
    sl)
      staged_path="${STAGED_LIB_DIR}/${artifact}"
      legacy_path="${QMAKE_SL_LIB}"
      ;;
    lib)
      staged_path="${STAGED_LIB_DIR}/${artifact}"
      legacy_path="${QMAKE_LIB_DIR}/${artifact}"
      ;;
    bin)
      staged_path="${STAGED_BIN_DIR}/${artifact}"
      legacy_path="${QMAKE_BIN_DIR}/${artifact}"
      ;;
    module)
      staged_path="${STAGED_LIB_DIR}/${artifact}"
      ;;
    *)
      echo "UNKNOWN artifact kind '${kind}' for ${artifact}"
      missing=1
      return
      ;;
  esac

  if [ "${mode}" = "executable" ]; then
    check_executable "staged cmake install ${artifact}" "${staged_path}"
  elif [ "${mode}" = "file" ]; then
    check_file "staged cmake install ${artifact}" "${staged_path}"
  else
    echo "UNKNOWN artifact mode '${mode}' for ${artifact}"
    missing=1
    return
  fi

  if [ "${legacy}" = "qmake" ]; then
    if [ "${mode}" = "executable" ]; then
      check_executable "qmake ${artifact}" "${legacy_path}"
    else
      check_file "qmake ${artifact}" "${legacy_path}"
    fi
  elif [ "${legacy}" = "cmake-only" ]; then
    :
  else
    echo "UNKNOWN legacy policy '${legacy}' for ${artifact}"
    missing=1
  fi
}

while IFS=$'\t' read -r kind artifact legacy mode; do
  case "${kind}" in
    ""|\#*)
      continue
      ;;
  esac
  if [ -z "${artifact:-}" ] || [ -z "${legacy:-}" ] || [ -z "${mode:-}" ]; then
    echo "INVALID artifact manifest row: kind='${kind}' artifact='${artifact:-}' legacy='${legacy:-}' mode='${mode:-}'"
    missing=1
    continue
  fi
  check_manifest_entry "${kind}" "${artifact}" "${legacy}" "${mode}"
done < "${ARTIFACT_MANIFEST}"

if [ "${missing}" -ne 0 ]; then
  echo "Staged CMake install artifact parity check failed."
  exit 1
fi

echo "Staged CMake install artifact parity check passed."
