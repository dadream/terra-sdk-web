#!/bin/bash
# Terraviz Legacy Core (Ratman) 全量一键编译脚本
# 运行环境：Docker 容器 (qt-dev-env)

set -e

# 配置路径
WKSP_DIR="/wksp"
LOG_DIR="${WKSP_DIR}/build/logs"
mkdir -p "${LOG_DIR}"
LOG_FILE="${LOG_DIR}/build_$(date +%Y%m%d_%H%M%S).log"
PREFIX="${WKSP_DIR}/output"

# 编译目录
BUILD_ROOT="${WKSP_DIR}/build"
BUILD_SL="${BUILD_ROOT}/sl"
BUILD_QMAKECONFIG="${BUILD_ROOT}/qmakeconfig"
BUILD_BASE="${BUILD_ROOT}/base"
BUILD_RATMAN="${BUILD_ROOT}/ratman"

# 导出环境变量，确保 qmake 子项目能读取到
export PREFIX
export QMAKE_CXX=mpicxx
export QMAKE_CC=mpicc
export QMAKE_LINK=mpicxx

# 创建 .qmake.cache 以强制传递 PREFIX
echo "PREFIX = ${PREFIX}" > "${BUILD_ROOT}/.qmake.cache"
echo "QMAKE_CXX = mpicxx" >> "${BUILD_ROOT}/.qmake.cache"
echo "QMAKE_CC = mpicc" >> "${BUILD_ROOT}/.qmake.cache"
echo "QMAKE_LINK = mpicxx" >> "${BUILD_ROOT}/.qmake.cache"

# 确保目录存在
mkdir -p "${BUILD_SL}" "${BUILD_QMAKECONFIG}" "${BUILD_BASE}" "${BUILD_RATMAN}"
mkdir -p "${PREFIX}/lib" "${PREFIX}/include"

echo "=========================================================="
echo "开始全量编译项目: $(date)"
echo "日志文件: ${LOG_FILE}"
echo "=========================================================="

# 1. 环境初始化
echo "[1/6] 正在初始化环境..." | tee -a "${LOG_FILE}"
ln -sf "${PREFIX}/lib64" "${PREFIX}/lib_link" 2>/dev/null || true

# 2. 编译并安装 spacelib (CMake)
echo "[2/6] 正在构建 spacelib (CMake)..." | tee -a "${LOG_FILE}"
cd "${BUILD_SL}"
cmake -DCMAKE_INSTALL_PREFIX="${PREFIX}" \
      -DCMAKE_BUILD_TYPE=Release \
      -DSL_TEST=ON \
      "${WKSP_DIR}/src/spacelib" >> "${LOG_FILE}" 2>&1
make -j$(nproc) install >> "${LOG_FILE}" 2>&1

# 3. 编译并安装 qmakeconfig (QMake)
echo "[3/6] 正在构建 qmakeconfig..." | tee -a "${LOG_FILE}"
cd "${BUILD_QMAKECONFIG}"
qmake "${WKSP_DIR}/src/ratman/qmakeconfig/qmakeconfig.pro" \
    PREFIX="${PREFIX}" >> "${LOG_FILE}" 2>&1
make install >> "${LOG_FILE}" 2>&1

# 4. 编译并安装 base (QMake)
echo "[4/6] 正在构建 ratman/base..." | tee -a "${LOG_FILE}"
cd "${BUILD_BASE}"
qmake "${WKSP_DIR}/src/ratman/base/base.pro" \
    PREFIX="${PREFIX}" \
    INCLUDEPATH+="${PREFIX}/include" \
    LIBS+="-L${PREFIX}/lib" >> "${LOG_FILE}" 2>&1
make -j$(nproc) install >> "${LOG_FILE}" 2>&1

# 5. 修复库链接 (确保 ratman 能找到前面编译的库)
echo "[5/6] 正在刷新库链接..." | tee -a "${LOG_FILE}"
# 链接 lib64 下的所有 .a 到 lib 目录，供 -L/wksp/output/lib 参数使用
find "${PREFIX}/lib64" -name "*.a" -exec ln -sf {} "${PREFIX}/lib/" \; 2>/dev/null || true

# 6. 编译并安装 ratman (QMake)
echo "[6/6] 正在构建 ratman/ratman..." | tee -a "${LOG_FILE}"
cd "${BUILD_RATMAN}"
qmake "${WKSP_DIR}/src/ratman/ratman/ratman.pro" \
    PREFIX="${PREFIX}" \
    RATMAN_DIR="${WKSP_DIR}/src/ratman/ratman" \
    RATMAN_BUILD_DIR="${BUILD_RATMAN}" \
    QMAKE_CXX=mpicxx QMAKE_CC=mpicc QMAKE_LINK=mpicxx \
    LIBS+="-L${PREFIX}/lib" >> "${LOG_FILE}" 2>&1

# 先编译所有子模块 (主要是库)
echo "   -> 正在编译模块..." | tee -a "${LOG_FILE}"
make -j$(nproc) >> "${LOG_FILE}" 2>&1 || {
    echo "   -> 第一次编译失败，尝试修复库链接并重试..." | tee -a "${LOG_FILE}"
    # 尝试把所有生成的 .a 文件都找出来放到 lib 目录
    find . -name "*.a" -exec cp {} "${PREFIX}/lib/" \; 2>/dev/null || true
    make -j$(nproc) >> "${LOG_FILE}" 2>&1
}

echo "   -> 正在安装..." | tee -a "${LOG_FILE}"
make install >> "${LOG_FILE}" 2>&1

if grep -n "warning:" "${LOG_FILE}"; then
    echo "Compiler warning gate failed. See ${LOG_FILE}" >&2
    exit 1
fi
echo "Compiler warning gate passed."

echo "=========================================================="
echo "编译完成！"
echo "二进制文件位于: ${PREFIX}/bin"
echo "日志文件详情: ${LOG_FILE}"
echo "=========================================================="
