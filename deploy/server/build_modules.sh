#!/bin/bash
# 在 qt-dev-env 容器中编译 Apache 模块
# 用法: docker run --rm -v /home/holo/wksp/terraviz/workspace_old:/wksp qt-dev-env /wksp/deploy/server/build_modules.sh
set -e

OUTDIR="/wksp_v4/deploy/server"
SRCDIR="/wksp/src/ratman"

echo "=== Building mod_vicrepo ==="
cd "${SRCDIR}/apache_mod_vicrepo"

# 修正 Makefile 中的 apxs 路径，创建定制编译
# 注意: mod_vicrepo.cpp 需要 unistd.h (getpid) 和 cstdio (fprintf)
g++ -c -fPIC \
    -include unistd.h -include cstdio \
    -I/wksp/output/include \
    $(pkg-config --cflags Qt5Core 2>/dev/null || echo "-I/usr/include/x86_64-linux-gnu/qt5/QtCore -I/usr/include/x86_64-linux-gnu/qt5") \
    -I/usr/include/apache2 -I/usr/include/apr-1.0 \
    -Wall -o mod_vicrepo.o mod_vicrepo.cpp

g++ -fPIC -shared -o mod_vicrepo.so mod_vicrepo.o \
    -L/wksp/output/lib64 -L/wksp/output/lib \
    -lvic_vfs -lsl -lcurl -ldb -lQt5Core

echo "  -> mod_vicrepo.so built"
file mod_vicrepo.so

echo ""
echo "=== Building mod_victms ==="
cd "${SRCDIR}/apache_mod_victms"

# standalone: 复制依赖源文件
cp ../base/src/vic/xml/tinyxml.h .
cp ../base/src/vic/xml/tinyxml.cpp .
cp ../base/src/vic/xml/tinyxmlerror.cpp .
cp ../base/src/vic/xml/tinyxmlparser.cpp .
cp ../base/src/vic/xml/tinystr.h .
cp ../base/src/vic/xml/tinystr.cpp .
cp ../base/src/vic/xml/document.hpp .
cp ../base/src/vic/xml/document.cpp .
cp ../ratman/src/vic/geo/base/tilemap_config.hpp .
cp ../ratman/src/vic/geo/base/tilemap_config.cpp .
cp ../ratman/src/vic/geo/base/victms_conventions.hpp .

CXXFLAGS="-fPIC -Wall -DVIC_STANDALONE=1 -DTINYXML_NAMESPACE=my_tinyxml -DTIXML_USE_STL"
APXS_CFLAGS="-pipe -g -O2"

# 编译所有目标文件
for src in mod_victms tilemap_config document tinyxml tinyxmlerror tinyxmlparser; do
    echo "  compiling ${src}.cpp ..."
    g++ -c ${CXXFLAGS} -include unistd.h -I. \
        -I/usr/include/apache2 -I/usr/include/apr-1.0 \
        ${APXS_CFLAGS} -o ${src}.o ${src}.cpp
done

# 链接
g++ -fPIC -shared -o mod_victms.so \
    mod_victms.o tilemap_config.o document.o tinyxml.o tinyxmlerror.o tinyxmlparser.o

echo "  -> mod_victms.so built"
file mod_victms.so

echo ""
echo "=== Copying modules to output ==="
mkdir -p "${OUTDIR}"
cp "${SRCDIR}/apache_mod_vicrepo/mod_vicrepo.so" "${OUTDIR}/"
cp "${SRCDIR}/apache_mod_victms/mod_victms.so" "${OUTDIR}/"
ls -la "${OUTDIR}/"
echo "Done. Modules in deploy/server/"
