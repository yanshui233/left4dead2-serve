#!/usr/bin/env bash
# 彻底卸载 L4D2 服务器（停容器 + 删镜像 + 删 20 GB 左右的文件 + 删 l4d2ctl）
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "请用 root 运行（sudo bash uninstall.sh）"; exit 1; }

INSTALL_DIR="${INSTALL_DIR:-/opt/l4d2}"

docker rm -f l4d2 >/dev/null 2>&1 || true
docker image rm \
    swr.cn-north-4.myhuaweicloud.com/ddn-k8s/docker.io/left4devops/l4d2:latest \
    docker.io/left4devops/l4d2:latest >/dev/null 2>&1 || true
rm -f /usr/local/bin/l4d2ctl
rm -rf "$INSTALL_DIR"

echo "[+] 已卸载：容器、镜像、$INSTALL_DIR 全部删除"
echo "    如果实例还要继续用，记得去控制台把安全组规则也清掉；不用了就直接释放实例。"
