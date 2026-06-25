#!/bin/bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
ARTIFACT_MANIFEST=${ARTIFACT_MANIFEST:-"${ROOT_DIR}/build/cmake_artifacts.tsv"}

if [ ! -f "${ARTIFACT_MANIFEST}" ]; then
  echo "MISSING artifact manifest: ${ARTIFACT_MANIFEST}"
  exit 1
fi

declare -A seen_artifacts=()
row_count=0
error_count=0

validate_row() {
  local line_no=$1
  local kind=$2
  local artifact=$3
  local legacy=$4
  local mode=$5
  local extra=${6:-}
  local key=

  if [ -n "${extra}" ]; then
    echo "INVALID row ${line_no}: too many columns"
    error_count=$((error_count + 1))
    return
  fi

  if [ -z "${kind}" ] || [ -z "${artifact}" ] || [ -z "${legacy}" ] || [ -z "${mode}" ]; then
    echo "INVALID row ${line_no}: expected kind, artifact, legacy, mode"
    error_count=$((error_count + 1))
    return
  fi

  case "${kind}" in
    sl|lib|bin|module)
      ;;
    *)
      echo "INVALID row ${line_no}: unknown kind '${kind}'"
      error_count=$((error_count + 1))
      ;;
  esac

  case "${legacy}" in
    qmake|cmake-only)
      ;;
    *)
      echo "INVALID row ${line_no}: unknown legacy policy '${legacy}'"
      error_count=$((error_count + 1))
      ;;
  esac

  case "${mode}" in
    file|executable)
      ;;
    *)
      echo "INVALID row ${line_no}: unknown mode '${mode}'"
      error_count=$((error_count + 1))
      ;;
  esac

  if [[ "${artifact}" == */* ]] || [[ "${artifact}" == *..* ]]; then
    echo "INVALID row ${line_no}: artifact must be a filename, got '${artifact}'"
    error_count=$((error_count + 1))
  fi

  if [ "${kind}" = "sl" ] && { [ "${artifact}" != "libsl.a" ] || [ "${legacy}" != "qmake" ] || [ "${mode}" != "file" ]; }; then
    echo "INVALID row ${line_no}: sl entry must be 'sl	libsl.a	qmake	file'"
    error_count=$((error_count + 1))
  fi

  key="${kind}:${artifact}"
  if [ -n "${seen_artifacts[${key}]:-}" ]; then
    echo "INVALID row ${line_no}: duplicate artifact '${key}' also declared on row ${seen_artifacts[${key}]}"
    error_count=$((error_count + 1))
  else
    seen_artifacts["${key}"]="${line_no}"
  fi

  row_count=$((row_count + 1))
}

line_no=0
while IFS=$'\t' read -r kind artifact legacy mode extra || [ -n "${kind:-}" ]; do
  line_no=$((line_no + 1))
  case "${kind}" in
    ""|\#*)
      continue
      ;;
  esac
  validate_row "${line_no}" "${kind}" "${artifact:-}" "${legacy:-}" "${mode:-}" "${extra:-}"
done < "${ARTIFACT_MANIFEST}"

if [ "${row_count}" -eq 0 ]; then
  echo "INVALID artifact manifest: no artifact rows found"
  exit 1
fi

if [ "${error_count}" -ne 0 ]; then
  echo "Artifact manifest validation failed: ${error_count} error(s)."
  exit 1
fi

echo "Artifact manifest validation passed: ${row_count} artifact row(s)."
