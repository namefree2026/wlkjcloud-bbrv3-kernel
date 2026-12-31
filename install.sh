#!/usr/bin/env bash
# wlkjcloud BBRv3 kernel 7.3.11 one-click installer (Debian/Ubuntu, amd64/arm64)
set -euo pipefail
VERSION="7.3.11-wlkjcloud-bbrv3"
BASE_URL="${WLKJ_KERNEL_BASE_URL:-https://cael.cc.cd/kernel}"
die(){ echo "错误: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] || die "请用 root 运行"
[ -r /etc/os-release ] || die "无法识别系统"
. /etc/os-release
case "${ID:-}" in debian|ubuntu) ;; *) die "只支持 Debian/Ubuntu，当前: ${ID:-unknown}";; esac
[ -d /run/systemd/system ] || die "容器/非 systemd 环境不能换内核"
if [ -f /.dockerenv ] || grep -qaE 'docker|containerd|lxc' /proc/1/cgroup 2>/dev/null; then die "容器里不能换内核"; fi
command -v update-grub >/dev/null 2>&1 || die "未检测到 GRUB (update-grub)，不支持此引导方式"
[ -f /etc/default/grub ] || die "缺少 /etc/default/grub"
case "$(uname -m)" in
  x86_64) ARCH=amd64; IMG_SHA=af16c91ce597c964d303948f11b068ea5105e4204c511738d29a3445f9ea0453; HDR_SHA=a2bb20add33dd36e7d1582f70dc33b3a17ce649029ed0bd4dea2dcea0f6b9bfb;;
  aarch64) ARCH=arm64; IMG_SHA=dc945541526bbd407354e5429ab5aafd55b3c977e59e878ed065064840f7868d; HDR_SHA=1f53d17c7ad5554c358ca3d76fe3b6493aa01f93a3cd0995c5deb93b9bea1a56;;
  *) die "不支持的架构: $(uname -m)";;
esac
IMG="linux-image-${VERSION}_1_${ARCH}.deb"
HDR="linux-headers-${VERSION}_1_${ARCH}.deb"
echo "==> 系统 $PRETTY_NAME / 架构 $ARCH / 当前内核 $(uname -r)"
echo "==> 将安装 $VERSION，旧内核保留作回滚"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cd "$TMP"
for f in "$IMG" "$HDR"; do
  echo "==> 下载 $f"
  curl -fL --retry 3 -o "$f" "$BASE_URL/$f" || wget -O "$f" "$BASE_URL/$f" || die "下载失败 $f"
done
echo "$IMG_SHA  $IMG" | sha256sum -c - || die "image sha256 不匹配，停止"
echo "$HDR_SHA  $HDR" | sha256sum -c - || die "headers sha256 不匹配，停止"
echo "==> 设置 GRUB 菜单常显 10 秒"
cp -a /etc/default/grub "/etc/default/grub.bak-$(date +%Y%m%d%H%M%S)"
sed -i 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=10/; s/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
grep -q '^GRUB_TIMEOUT=' /etc/default/grub || echo 'GRUB_TIMEOUT=10' >> /etc/default/grub
grep -q '^GRUB_TIMEOUT_STYLE=' /etc/default/grub || echo 'GRUB_TIMEOUT_STYLE=menu' >> /etc/default/grub
OLD_KERNEL="$(uname -r)"
echo "==> 安装内核包（旧内核 $OLD_KERNEL 保留）"
DEBIAN_FRONTEND=noninteractive dpkg -i "$IMG" "$HDR" || { apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -f install -y; }
[ -f "/boot/vmlinuz-${VERSION}" ] || die "新内核镜像未就位，停止，不要重启"
modinfo -k "$VERSION" nf_nat >/dev/null 2>&1 || die "nf_nat 模块验证失败，停止，不要重启"
update-grub
grep -q "$OLD_KERNEL" /boot/grub/grub.cfg || echo "警告: GRUB 菜单未找到旧内核 $OLD_KERNEL，重启前请人工确认回滚项"
cat > /etc/sysctl.d/99-wlkjcloud-bbr3.conf <<'EOF'
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr3
EOF
echo "==> 安装完成。重启后验证:"
echo "    uname -r   # 应为 $VERSION"
echo "    sysctl net.ipv4.tcp_congestion_control net.core.default_qdisc   # bbr3 / fq"
echo "回滚: 重启时在 GRUB 菜单选旧内核 $OLD_KERNEL 启动，进系统后 apt purge linux-image-${VERSION} linux-headers-${VERSION} && update-grub"
read -r -p "现在重启吗? [y/N] " ans
case "$ans" in y|Y) reboot;; *) echo "未重启，手动 reboot 生效";; esac
