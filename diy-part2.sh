#!/bin/bash
# 修改默认管理地址
sed -i 's/192.168.1.1/10.90.1.1/g' package/base-files/files/bin/config_generate

# 修复 homeproxy 在 ImmortalWrt master 下的 hosts.getIPHints 报错 (#683)
for f in feeds/smpackage/luci-app-homeproxy/htdocs/luci-static/resources/view/homeproxy/client.js \
         feeds/luci/applications/luci-app-homeproxy/htdocs/luci-static/resources/view/homeproxy/client.js; do
  [ -f "$f" ] && sed -i -E 's/(hosts[[:space:]]*=[[:space:]]*data\[2\])\?\.hosts;/\1;/g' "$f"
done

# 预置 Docker 使用 nftables 后端及日志限制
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

# 首次启动自动设置：上海时区 + 原版 bootstrap 主题 + 关闭 dockerd 的 legacy iptables 开关
mkdir -p files/etc/uci-defaults
cat <<'EOF' > files/etc/uci-defaults/99-custom-defaults
uci -q set system.@system[0].zonename='Asia/Shanghai'
uci -q set system.@system[0].timezone='CST-8'
uci -q commit system
uci -q set luci.main.mediaurlbase='/luci-static/bootstrap'
uci -q commit luci
uci -q set dockerd.globals.iptables='0'
uci -q commit dockerd
exit 0
EOF



# GCC 15 在 shadowsocksr-libev 的 alarm_func() 信号处理函数上启用了
# 兼容性检查；signal() 要求处理函数接收 int 参数。
check_file="feeds/smpackage/shadowsocksr-libev/src/server/check.c"
if [ -f "$check_file" ] && grep -q '^static void alarm_func()$' "$check_file"; then
  sed -i '/^static void alarm_func()$/,+1c\
static void alarm_func(int sig)\
{\
    (void)sig;' "$check_file"
fi
