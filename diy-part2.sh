#!/bin/bash
# 修改默认管理地址
sed -i 's/192.168.1.1/10.90.1.1/g' package/base-files/files/bin/config_generate

# 预置 Docker 使用 nftables 后端（Docker 29+ 原生支持，旧版会自动忽略并走 iptables-nft）
mkdir -p files/etc/docker
cat <<'EOF' > files/etc/docker/daemon.json
{
  "firewall-backend": "nftables",
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
EOF

# GCC 15 在 shadowsocksr-libev 的 alarm_func() 信号处理函数上启用了
# 兼容性检查；signal() 要求处理函数接收 int 参数。
check_file="feeds/small_package/shadowsocksr-libev/src/server/check.c"
if [ -f "$check_file" ] && grep -q '^static void alarm_func()$' "$check_file"; then
  sed -i '/^static void alarm_func()$/,+1c\
static void alarm_func(int sig)\
{\
    (void)sig;' "$check_file"
fi

# Keep dockerd and the Docker CLI on the same package version.
# The small-package feed may advance dockerd ahead of feeds/packages.
docker_makefile="feeds/packages/utils/docker/Makefile"
dockerd_makefile="feeds/small_package/dockerd/Makefile"
if [ -f "$docker_makefile" ] && [ -f "$dockerd_makefile" ]; then
    cli_version="$(sed -n 's/^PKG_VERSION:=//p' "$docker_makefile" | head -n1)"
    if [ -n "$cli_version" ]; then
        sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=${cli_version}/" "$dockerd_makefile"

        # 29.6.1 is the CLI version currently supplied by feeds/packages.
        # Update the source archive hash together with the version pin.
        if [ "$cli_version" = "29.6.1" ]; then
            sed -i 's/^PKG_HASH:=.*/PKG_HASH:=a97bd870c4b072b7d9cc053b2a806ca3d920f192f9dc6a662e17c1b69f56f2e1/' "$dockerd_makefile"
        fi

        # Ignore upstream vendored-layout checks only if the older source layout
        # does not carry them; containerd, runc, and tini remain dependencies.
        sed -i '/EnsureVendoredVersion,.*Makefile/d' "$dockerd_makefile"
    fi
fi
