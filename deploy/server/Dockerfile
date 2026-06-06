FROM ubuntu:20.04

ENV DEBIAN_FRONTEND=noninteractive

# 优化 1: 禁用 APT 语言翻译包下载
RUN echo 'Acquire::Languages "none";' > /etc/apt/apt.conf.d/99translations

# 优化 2: 替换清华源（包括安全更新源）并安装最小运行时依赖（添加 --no-install-recommends 且深度清理缓存）
RUN sed -i -e 's|http://archive.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' \
           -e 's|http://security.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' \
           /etc/apt/sources.list \
    && apt-get update && apt-get install -y --no-install-recommends \
        apache2 \
        libdb5.3 \
        libcurl4 \
        libqt5core5a \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/* \
    && rm -f /etc/apache2/sites-enabled/*default*

# 安装 Apache 模块
COPY mod_vicrepo.so /usr/lib/apache2/modules/
COPY mod_victms.so /usr/lib/apache2/modules/

# Apache 模块加载配置
COPY 99_mod_vicrepo.conf /etc/apache2/mods-available/vicrepo.load
COPY 99_mod_victms.conf /etc/apache2/mods-available/victms.load

# 站点配置
COPY apache2-site.conf /etc/apache2/sites-available/terraviz.conf

# 启动脚本
COPY start.sh /start.sh
RUN chmod +x /start.sh

RUN mkdir -p /var/www/data

EXPOSE 80
CMD ["/start.sh"]
