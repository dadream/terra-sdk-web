#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
ARTIFACT_MANIFEST=${ARTIFACT_MANIFEST:-"${ROOT_DIR}/build/cmake_artifacts.tsv"}
CMAKE_LIB_DIR=${CMAKE_LIB_DIR:-"${ROOT_DIR}/workspace_old/build/cmake"}
CMAKE_BIN_DIR=${CMAKE_BIN_DIR:-"${ROOT_DIR}/workspace_old/build/cmake"}
CMAKE_ARTIFACT_REGISTRY=${CMAKE_ARTIFACT_REGISTRY:-"${CMAKE_LIB_DIR}/terra_sdk_cmake_artifacts.tsv"}
CMAKE_SL_LIB=${CMAKE_SL_LIB:-"${ROOT_DIR}/workspace_old/build/sl/src/sl/libsl.a"}
LEGACY_SL_LIB=${LEGACY_SL_LIB:-"${ROOT_DIR}/workspace_old/output/lib/libsl.a"}
QMAKE_LIB_DIR=${QMAKE_LIB_DIR:-"${ROOT_DIR}/workspace_old/output/lib64"}
QMAKE_BIN_DIR=${QMAKE_BIN_DIR:-"${ROOT_DIR}/workspace_old/output/bin"}

echo "Checking CMake/qmake library artifact parity..."
echo "Artifact manifest: ${ARTIFACT_MANIFEST}"
echo "CMake artifact registry: ${CMAKE_ARTIFACT_REGISTRY}"
echo "CMake SL lib: ${CMAKE_SL_LIB}"
echo "legacy SL lib: ${LEGACY_SL_LIB}"
echo "CMake libs: ${CMAKE_LIB_DIR}"
echo "qmake libs: ${QMAKE_LIB_DIR}"
echo "CMake bins: ${CMAKE_BIN_DIR}"
echo "qmake bins: ${QMAKE_BIN_DIR}"
echo "CMake-only modules: ${CMAKE_LIB_DIR}"

missing=0

if [ ! -f "${ARTIFACT_MANIFEST}" ]; then
  echo "MISSING artifact manifest: ${ARTIFACT_MANIFEST}"
  exit 1
fi

ARTIFACT_MANIFEST="${ARTIFACT_MANIFEST}" bash "${ROOT_DIR}/build/validate_cmake_artifacts_manifest.sh"

compare_cmake_artifact_registry() {
  local line_no=0
  local row_count=0
  local kind=
  local artifact=
  local legacy=
  local mode=
  local extra=
  local key=

  declare -A manifest_entries=()
  declare -A registry_entries=()

  if [ ! -f "${CMAKE_ARTIFACT_REGISTRY}" ]; then
    echo "MISSING CMake artifact registry: ${CMAKE_ARTIFACT_REGISTRY}"
    missing=1
    return
  fi

  while IFS=$'\t' read -r kind artifact legacy mode extra || [ -n "${kind:-}" ]; do
    case "${kind}" in
      ""|\#*)
        continue
        ;;
    esac
    if [ "${kind}" = "sl" ]; then
      continue
    fi
    key="${kind}:${artifact}:${mode}"
    manifest_entries["${key}"]=1
  done < "${ARTIFACT_MANIFEST}"

  while IFS=$'\t' read -r kind artifact mode extra || [ -n "${kind:-}" ]; do
    line_no=$((line_no + 1))
    case "${kind}" in
      ""|\#*)
        continue
        ;;
    esac
    row_count=$((row_count + 1))
    if [ -n "${extra:-}" ]; then
      echo "INVALID CMake artifact registry row ${line_no}: too many columns"
      missing=1
      continue
    fi
    if [ -z "${kind:-}" ] || [ -z "${artifact:-}" ] || [ -z "${mode:-}" ]; then
      echo "INVALID CMake artifact registry row ${line_no}: expected kind, artifact, mode"
      missing=1
      continue
    fi
    case "${kind}" in
      lib|bin|module)
        ;;
      *)
        echo "INVALID CMake artifact registry row ${line_no}: unknown kind '${kind}'"
        missing=1
        continue
        ;;
    esac
    case "${mode}" in
      file|executable)
        ;;
      *)
        echo "INVALID CMake artifact registry row ${line_no}: unknown mode '${mode}'"
        missing=1
        continue
        ;;
    esac
    if [[ "${artifact}" == */* ]] || [[ "${artifact}" == *..* ]]; then
      echo "INVALID CMake artifact registry row ${line_no}: artifact must be a filename, got '${artifact}'"
      missing=1
      continue
    fi

    key="${kind}:${artifact}:${mode}"
    if [ -n "${registry_entries[${key}]:-}" ]; then
      echo "INVALID CMake artifact registry row ${line_no}: duplicate artifact '${key}'"
      missing=1
      continue
    fi
    registry_entries["${key}"]=1
    if [ -z "${manifest_entries[${key}]:-}" ]; then
      echo "CMAKE REGISTRY artifact missing from manifest: ${key}"
      missing=1
    fi
  done < "${CMAKE_ARTIFACT_REGISTRY}"

  if [ "${row_count}" -eq 0 ]; then
    echo "INVALID CMake artifact registry: no artifact rows found"
    missing=1
  fi

  for key in "${!manifest_entries[@]}"; do
    if [ -z "${registry_entries[${key}]:-}" ]; then
      echo "MANIFEST artifact missing from CMake registry: ${key}"
      missing=1
    fi
  done

  if [ "${missing}" -eq 0 ]; then
    echo "CMake artifact registry matches manifest entries."
  fi
}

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

compare_cmake_artifact_registry

check_executable() {
  local label=$1
  local path=$2

  check_file "${label}" "${path}"
  if [ ! -x "${path}" ]; then
    echo "NOT EXECUTABLE ${label}: ${path}"
    missing=1
    return
  fi
}

check_manifest_entry() {
  local kind=$1
  local artifact=$2
  local legacy=$3
  local mode=$4
  local cmake_path=
  local legacy_path=

  case "${kind}" in
    sl)
      cmake_path="${CMAKE_SL_LIB}"
      legacy_path="${LEGACY_SL_LIB}"
      ;;
    lib)
      cmake_path="${CMAKE_LIB_DIR}/${artifact}"
      legacy_path="${QMAKE_LIB_DIR}/${artifact}"
      ;;
    bin)
      cmake_path="${CMAKE_BIN_DIR}/${artifact}"
      legacy_path="${QMAKE_BIN_DIR}/${artifact}"
      ;;
    module)
      cmake_path="${CMAKE_LIB_DIR}/${artifact}"
      ;;
    *)
      echo "UNKNOWN artifact kind '${kind}' for ${artifact}"
      missing=1
      return
      ;;
  esac

  if [ "${mode}" = "executable" ]; then
    check_executable "cmake ${artifact}" "${cmake_path}"
  elif [ "${mode}" = "file" ]; then
    if [ "${legacy}" = "cmake-only" ]; then
      check_file "cmake-only ${artifact}" "${cmake_path}"
    else
      check_file "cmake ${artifact}" "${cmake_path}"
    fi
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
  elif [ "${legacy}" != "cmake-only" ]; then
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
  echo "CMake/qmake artifact parity check failed."
  exit 1
fi

echo "CMake/qmake artifact parity check passed."
