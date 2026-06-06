# 使用官方的 Ubuntu 作为基础镜像
FROM ubuntu:20.04

# 设置环境变量为非交互模式
ENV DEBIAN_FRONTEND=noninteractive
ENV XDG_RUNTIME_DIR=/tmp/runtime-docker

# 优化 1: 禁用 APT 语言翻译包下载以减少更新时间和索引大小
RUN echo 'Acquire::Languages "none";' > /etc/apt/apt.conf.d/99translations

# 优化 2: 同时替换 archive 和 security 为国内镜像源（清华源），加速所有包的下载
RUN sed -i -e 's|http://archive.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' \
           -e 's|http://security.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' \
           /etc/apt/sources.list

# 安装依赖和 Qt 开发库（已移除 qtcreator 并添加 --no-install-recommends）
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    cmake git wget sudo vim \
    libgl1-mesa-dev libglu1-mesa-dev freeglut3-dev mesa-utils \
    qt5-default libqt5opengl5-dev \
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
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*

# 优化 3: 创建并将 /tmp/runtime-docker 设为 1777 权限（带粘滞位的全局可写，类似于 /tmp）
# 解决在使用 `docker run --user` 传入不同宿主机 UID 时，因所有者不符导致 Qt 无法使用该目录的权限问题
RUN mkdir -p /tmp/runtime-docker && chmod 1777 /tmp/runtime-docker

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
