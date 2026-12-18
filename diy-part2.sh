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
