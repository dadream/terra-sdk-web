#!/bin/bash
set -e

DATA_DIR="/var/www/data"
WWW_DIR="/var/www/html"

echo "=== Terraviz Server Setup ==="

# --------------- 数据路径准备 ---------------
# 创建 vicrepo 路径 → 指向数据目录（mod_vicrepo 需要 .xml/.root/.data 文件在同一目录）
ln -sfn "${DATA_DIR}" "${WWW_DIR}/vicrepo"

# --------------- mod_victms 目录结构 ---------------
# TMS 协议 URL: /victms/1.0.0/{tilemap}/{level}/{x}/{y}.{ext}
# mod_victms 从 r->filename 中查找 "/victms" 定位配置目录
VICTMS_DIR="${WWW_DIR}/victms"

mkdir -p "${VICTMS_DIR}/1.0.0"

# 合并所有 tilemap 的配置到 config.xml
cat > "${VICTMS_DIR}/config.xml" << 'XMLEOF'
<?xml version="1.0" encoding="UTF-8" ?>
<victms>
<tilemap
  name="ps-quadtree"
  profile="none"
  mime-type="image/jpeg"
  extension="jpg"
  max-level="26"
  srs="EPSG:4326"
  bbox_lo_0="0"
  bbox_lo_1="0"
  bbox_hi_0="16384"
  bbox_hi_1="16384"
  nu="1"
  nv="1"
  img_width="256"
  img_height="256"
/>
<tilemap
  name="blue-marble-global-geodetic"
  profile="global-geodetic"
  mime-type="image/jpeg"
  extension="jpg"
  max-level="26"
/>
</victms>
XMLEOF

# 将 tilemap 名映射到实际四叉树目录（使用绝对路径避免软链层级错误）
ln -sfn "/var/www/data/ps/ps-quadtree" "${VICTMS_DIR}/1.0.0/ps-quadtree"
ln -sfn "/var/www/data/globe/globe-quadtree" "${VICTMS_DIR}/1.0.0/blue-marble-global-geodetic"

echo "Data links created."

# --------------- 权限对齐 ---------------
# 数据目录来自宿主机挂载，所有者 UID 可能与 www-data 不同。
# 让 Apache 以数据目录所有者的 UID/GID 运行，确保可以读取和跟随软链。
DATA_UID=$(stat -c '%u' "${DATA_DIR}")
DATA_GID=$(stat -c '%g' "${DATA_DIR}")

if [ "${DATA_UID}" != "0" ]; then
    usermod -u "${DATA_UID}" www-data 2>/dev/null || true
    groupmod -g "${DATA_GID}" www-data 2>/dev/null || true
    echo "Apache running as UID:${DATA_UID} GID:${DATA_GID}"
fi

# --------------- Apache 配置 ---------------
# 加载模块
ln -sf /etc/apache2/mods-available/vicrepo.load /etc/apache2/mods-enabled/vicrepo.load
ln -sf /etc/apache2/mods-available/victms.load /etc/apache2/mods-enabled/victms.load

# 启用站点
ln -sf /etc/apache2/sites-available/terraviz.conf /etc/apache2/sites-enabled/terraviz.conf

# 确保 DocumentRoot 存在
mkdir -p "${WWW_DIR}"

echo "Apache configured. Starting..."
echo "  Data dir:    ${DATA_DIR}"
echo "  VicRepo:     http://localhost/vicrepo/{ps,globe}/terrain.data.vicrepo"
echo "  TMS:         http://localhost/victms/"
echo ""

# 前台运行 Apache
exec apache2ctl -D FOREGROUND
