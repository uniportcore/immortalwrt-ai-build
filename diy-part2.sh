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
# The small-package feed can advance dockerd ahead of feeds/packages.
docker_makefile="feeds/packages/utils/docker/Makefile"
dockerd_makefile="feeds/small_package/dockerd/Makefile"
if [ -f "$docker_makefile" ] && [ -f "$dockerd_makefile" ]; then
    # The small-package feed can lag behind its Makefile and reference a removed
    # dockerd.uci-defaults file. The init script adds the same UCI network and
    # firewall configuration itself, so remove this stale install stanza.
    if [ ! -f "feeds/small_package/dockerd/files/dockerd.uci-defaults" ]; then
        sed -i '/$(INSTALL_DIR) $(1)\/etc\/uci-defaults/d' "$dockerd_makefile"
        sed -i '/$(INSTALL_DATA) \.\/files\/dockerd\.uci-defaults/d' "$dockerd_makefile"
    fi

    cli_version="$(sed -n 's/^PKG_VERSION:=//p' "$docker_makefile" | head -n1)"
    if [ -n "$cli_version" ]; then
        sed -i "s/^PKG_VERSION:=.*/PKG_VERSION:=${cli_version}/" "$dockerd_makefile"
        sed -i "s|^PKG_GIT_REF:=.*|PKG_GIT_REF:=docker-v${cli_version}|" "$dockerd_makefile"

        if [ "$cli_version" = "29.6.1" ]; then
            sed -i 's/^PKG_HASH:=.*/PKG_HASH:=a97bd870c4b072b7d9cc053b2a806ca3d920f192f9dc6a662e17c1b69f56f2e1/' "$dockerd_makefile"
            sed -i 's/^PKG_GIT_SHORT_COMMIT:=.*/PKG_GIT_SHORT_COMMIT:=8ec5ab3 # SHA1 used within the dockerd executables/' "$dockerd_makefile"

            git_short_commit_helper="feeds/small_package/dockerd/git-short-commit.sh"
            if [ ! -f "$git_short_commit_helper" ]; then
                echo "ERROR: missing dockerd tag helper: $git_short_commit_helper"
                exit 1
            fi
            if grep -Fq 's/^docker-//' "$git_short_commit_helper"; then
                if ! grep -Fq '# Remove docker- prefix if present' "$git_short_commit_helper"; then
                    echo "ERROR: unsupported docker- prefix handling in dockerd tag helper"
                    exit 1
                fi
                sed -i '/^# Remove docker- prefix if present/,/^GIT_REF=/d' "$git_short_commit_helper"
            fi
            if grep -Fq 's/^docker-//' "$git_short_commit_helper"; then
                echo "ERROR: dockerd tag helper still strips the docker- prefix"
                exit 1
            fi

            # Docker 29.6.1 vendors containerd 2.2.5, runc 1.3.6, and tini 0.19.0.
            containerd_makefile="feeds/packages/utils/containerd/Makefile"
            runc_makefile="feeds/packages/utils/runc/Makefile"
            tini_makefile="feeds/packages/utils/tini/Makefile"
            [ -f "$containerd_makefile" ] && grep -q '^PKG_VERSION:=2\.2\.5$' "$containerd_makefile" || {
                echo "ERROR: dockerd 29.6.1 requires containerd 2.2.5"
                exit 1
            }
            [ -f "$runc_makefile" ] && grep -q '^PKG_VERSION:=1\.3\.6$' "$runc_makefile" || {
                echo "ERROR: dockerd 29.6.1 requires runc 1.3.6"
                exit 1
            }
            [ -f "$tini_makefile" ] && grep -q '^PKG_VERSION:=0\.19\.0$' "$tini_makefile" || {
                echo "ERROR: dockerd 29.6.1 requires tini 0.19.0"
                exit 1
            }

            # Remove newer-layout checks that Docker 29.6.1 cannot satisfy.
            sed -i '/^define EnsureVendoredVersion/,/^endef$/d' "$dockerd_makefile"
            sed -i '/^define EnsureVendoredCommit/,/^endef$/d' "$dockerd_makefile"
            sed -i '/EnsureVendoredVersion/d; /EnsureVendoredCommit/d' "$dockerd_makefile"
        fi
    fi
fi
