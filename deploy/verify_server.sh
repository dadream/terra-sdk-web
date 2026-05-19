#!/bin/bash
# 服务端 API 验证脚本
# 用法: ./verify_server.sh [server_host] [server_port]
# 默认: localhost:8080

HOST="${1:-localhost}"
PORT="${2:-8080}"
BASE="http://${HOST}:${PORT}"
PASS=0
FAIL=0

check() {
    local name="$1"
    local method="$2"
    local url="$3"
    local expected_code="${4:-200}"

    local http_code
    http_code=$(curl -s -L -o /dev/null -w "%{http_code}" "${url}" 2>/dev/null)

    if [ "$http_code" = "$expected_code" ]; then
        echo "  PASS  $name (HTTP $http_code)"
        PASS=$((PASS + 1))
    else
        echo "  FAIL  $name (expected $expected_code, got $http_code)"
        echo "        curl -s -L ${url}"
        FAIL=$((FAIL + 1))
    fi
}

echo "=========================================="
echo " Terraviz Server API Verification"
echo " Target: ${BASE}"
echo "=========================================="
echo ""

# ---- mod_vicrepo ----
echo "[mod_vicrepo] Terrain Data Repository"
check "health check (ps)"        GET "${BASE}/vicrepo/ps/terrain.vicrepo?check=1"
check "health check (globe)"    GET "${BASE}/vicrepo/globe/terrain.vicrepo?check=1"
check "debug info (ps)"         GET "${BASE}/vicrepo/ps/terrain.vicrepo?debug=1"
check "terrain tile (ps)"       GET "${BASE}/vicrepo/ps/terrain.data.vicrepo?i=0&j=0&k=0"
check "terrain tile (globe)"    GET "${BASE}/vicrepo/globe/terrain.data.vicrepo?i=0&j=0&k=0"

echo ""

# ---- mod_victms ----
echo "[mod_victms] TMS Texture Tile Service"
check "TMS root resource"       GET "${BASE}/victms/"
check "TMS service resource"    GET "${BASE}/victms/1.0.0/"
check "tilemap ps-quadtree"     GET "${BASE}/victms/1.0.0/ps-quadtree/"
check "tilemap blue-marble"     GET "${BASE}/victms/1.0.0/blue-marble-global-geodetic/"
check "tile image (ps L0)"     GET "${BASE}/victms/1.0.0/ps-quadtree/0/0/0.jpg"
check "tile image (globe L0)"  GET "${BASE}/victms/1.0.0/blue-marble-global-geodetic/0/0/0.jpg"

echo ""
echo "=========================================="
echo " Results: ${PASS} passed, ${FAIL} failed"
echo "=========================================="

[ "$FAIL" -eq 0 ] && exit 0 || exit 1
