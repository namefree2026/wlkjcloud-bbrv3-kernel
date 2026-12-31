# wlkjcloud BBRv3 内核

Linux 7.3.11（最新 stable）+ Google BBRv3，签名 `-wlkjcloud-bbrv3`。配置基于官方/Joey 完整配置，只改签名与 BBRv3 默认，模块形态保留（NAT/Docker 可用），已在 amd64 与 arm64 共八台 VPS 实测。

## 支持系统

- Debian / Ubuntu，GRUB 引导
- amd64（x86_64）/ arm64（aarch64）
- 容器、非 GRUB 引导不支持，脚本会直接报错退出

## 一键安装

```bash
curl -fsSL https://cael.cc.cd/kernel/install.sh | sudo bash
```

脚本自动识别架构、下载对应 .deb 并核 sha256、设 GRUB 菜单常显 10 秒、保留旧内核、验证 nf_nat 模块、写入 bbr3+fq 持久化，最后询问是否重启。

## 重启后验证

```bash
uname -r
sysctl net.ipv4.tcp_congestion_control net.core.default_qdisc
```

应输出 `7.3.11-wlkjcloud-bbrv3`、`bbr3`、`fq`。

## 回滚 / 卸载

重启时在 GRUB 菜单选旧内核启动，进系统后：

```bash
apt purge linux-image-7.3.11-wlkjcloud-bbrv3 linux-headers-7.3.11-wlkjcloud-bbrv3
update-grub
```

## 风险提示

换内核有风险，可能起不来。装前先备份重要数据，确认有 VNC/救援模式可用再装；脚本会保留旧内核并把 GRUB 菜单设为常显 10 秒，起不来选旧内核回滚。

## 文件与校验

四个 .deb 与 SHA256SUMS 在 https://cael.cc.cd/kernel/ ，脚本内置 sha256 逐个核对，不匹配立即停止。
