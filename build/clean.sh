#!/bin/bash
# 清理旧版项目的编译中间件和产出物

ROOT_DIR=$(pwd)
BUILD_DIR="${ROOT_DIR}/build"
OUTPUT_DIR="${ROOT_DIR}/output"

echo "正在清理编译目录..."

if [ -d "${BUILD_DIR}" ]; then
    echo "删除 ${BUILD_DIR}..."
    rm -rf "${BUILD_DIR}"
fi

if [ -d "${OUTPUT_DIR}" ]; then
    echo "删除 ${OUTPUT_DIR}..."
    rm -rf "${OUTPUT_DIR}"
fi

echo "清理完成。"
