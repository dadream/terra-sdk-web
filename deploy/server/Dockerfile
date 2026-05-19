FROM ubuntu:20.04

ENV DEBIAN_FRONTEND=noninteractive

# 替换清华源并安装最小运行时依赖
RUN sed -i 's|http://archive.ubuntu.com/ubuntu/|http://mirrors.tuna.tsinghua.edu.cn/ubuntu/|g' /etc/apt/sources.list \
    && apt-get update && apt-get install -y \
        apache2 \
        libdb5.3 \
        libcurl4 \
        libqt5core5a \
    && rm -rf /var/lib/apt/lists/* \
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
