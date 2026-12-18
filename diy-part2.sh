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

# Docker 29.10.2 moved or removed the vendored dependency installer files.
# Remove only these upstream layout checks; the packages still provide the
# matching containerd, runc, and tini dependencies.
dockerd_makefile="feeds/small_package/dockerd/Makefile"
if [ -f "$dockerd_makefile" ]; then
    sed -i '/EnsureVendoredVersion,.*Makefile/d' "$dockerd_makefile"
fi
