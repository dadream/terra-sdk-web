# 使用官方的 Ubuntu 作为基础镜像
FROM ubuntu:20.04

# 设置环境变量为非交互模式
ENV DEBIAN_FRONTEND=noninteractive
ENV XDG_RUNTIME_DIR=/tmp/runtime-docker

# 替换为国内镜像源（清华源）
RUN sed -i 's|http://archive.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' /etc/apt/sources.list

# 安装依赖和 Qt 开发库
RUN apt-get update && apt-get install -y \
    build-essential \
    cmake git wget sudo vim \
    libgl1-mesa-dev libglu1-mesa-dev freeglut3-dev mesa-utils \
    qt5-default qtcreator \
    x11-apps xauth \
    libdb-dev libdb++-dev \
    libtinyxml-dev \
    openmpi-bin libopenmpi-dev \
    gdal-bin libgdal-dev \
    proj-bin libproj-dev \
    shapelib libshp-dev \
    libgle3-dev glew-utils libglew-dev \
    curl libcurl4-openssl-dev \
    apache2 apache2-dev \
    && rm -rf /var/lib/apt/lists/*

# 创建并设置 /tmp/runtime-docker 目录权限
RUN mkdir -p /tmp/runtime-docker && chmod 0700 /tmp/runtime-docker

# 创建一个新的用户和用户组，使用与宿主机用户相同的 UID 和 GID
ARG UID=1000
ARG GID=1000

# 添加名为 nav3d 的用户组和用户，并给用户组 su 权限
RUN groupadd -g ${GID} nav3d && useradd -u ${UID} -g nav3d -m nav3d && \
    usermod -aG sudo nav3d && \
    echo '%nav3d ALL=(ALL) NOPASSWD:ALL' >> /etc/sudoers

# 设置docker登录用户为 nav3d
USER nav3d

# 设置工作目录
WORKDIR /wksp

# 启动 /bin/bash
CMD ["/bin/bash"]
