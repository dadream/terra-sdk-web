# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目文档

- [项目架构](docs/ARCHITECTURE.md) — 依赖链、模块说明、应用程序
- [构建系统](docs/BUILD_SYSTEM.md) — Docker 环境、构建命令、关键问题
- [产出物与部署](docs/ARTIFACTS.md) — 可执行文件、静态库、头文件、Apache 扩展模块及部署架构
- [构建指南（原始）](workspace_old/docs/BUILD_GUIDE.md) — 遗留系统自带的构建与维护指南

## 运行时与部署

- [服务端 API 文档](docs/API.md) — mod_vicrepo / mod_victms API 端点说明
- [验证方案](docs/VERIFICATION.md) — 服务端验证步骤、客户端验证步骤、故障排查
- [服务端部署](deploy/server/) — Dockerfile、Apache 配置、启动脚本
- [客户端运行](deploy/client/run.sh) — 使用 qt-dev-env 镜像启动 viewer/nav3d
- [服务端验证脚本](deploy/verify_server.sh) — curl 自动化验证 11 个 API 端点

## 测试数据

`data/` 目录为 `/home/holo/wksp/terraviz/data/` 的软链接，包含两套数据集：

| 数据集 | 纹理 | 地形 |
|:---|:---|:---|
| **globe** | `globe/globe-quadtree/` — 四叉树纹理 | `globe/terrain.xml` / `terrain.root` / `terrain.data` |
| **ps** | `ps/ps-quadtree/` — 四叉树纹理 | `ps/terrain.xml` / `terrain.root` / `terrain.data` |

- `ground_truth/` — 验证基准数据
- `ps_16k_output/` — ps 16k 预处理输出
- `tmp/` — 临时文件

## 论文与报告

- [报告](docs/report.md)
- [论文: Web3D 2007 WSB-DAM](docs/web3d2007-wsbdam.pdf)
