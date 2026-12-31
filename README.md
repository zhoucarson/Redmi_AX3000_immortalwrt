# Redmi AX3000 NSS development

Experimental stock dual-slot build for Redmi AX3000 M81, based on
[Quens 207ff43](https://github.com/Quens/IPQ50XX-OpenWrt-NSS/commit/207ff4350b6d45b83e5d0c14080f40b200c7af98).
Use the `redmi_ax3000-24.10` branch for the existing ImmortalWrt build.
The upstream notes below describe the original multi-board distribution.

## Redmi AX3000 三个版本

| 版本 | 构建入口 | 功能 |
| --- | --- | --- |
| Stable | 在 `redmi_ax3000-24.10` 执行 `bash build-passwall.sh` | 保留 ImmortalWrt 24.10 和 PassWall |
| NSS Lite | `bash build-nss.sh lite` | 中文 LuCI、NSS 状态与连接、SQM、QoS、Mesh、ZRAM 和无线板级数据管理 |
| NSS Pro | `bash build-nss.sh pro` | 在 Lite 基础上增加 PassWall、Xray、dnsmasq-full、usteer、DDNS 和 LED 控制 |

Linux 构建会重新生成 `.config`。先执行 `bash scripts/test-redmi-bdf.sh` 和
`bash scripts/test-redmi-upgrade.sh`。产物分别存放在 `firmware/nss-lite` 和
`firmware/nss-pro`，旧参数 `passwall` 仍指向 Pro。两版的内核包需要分别保存。

本分支只适用于原厂双分区的 M81 和 M79A 系列。M79B、CR881x、AX3000T 和改版单分区设备不在适配范围。请勿跨布局刷写或强制通过设备校验。

1. 首次登录 192.168.9.1 后，在「系统 → AX3000」查看 2.4 GHz BDF，选择自动、M81、M79A 或仓库默认。也可用 `cr880x-bdf status` 查询，用 `cr880x-bdf auto`、`m81`、`m79a` 或 `default` 参数切换。重启后生效。优先使用自动模式，识别冲突或专用数据异常时保留默认文件。脚本不修改 ART。
2. 在同一页面管理 NSS 总开关、无线加速、TCP/UDP 排除端口和 CPU 调频。重启后从「状态」查看 NSS 加速计数。建议保持 1008 MHz。已有部分 IPQ5000 在 1296 MHz 下不稳定的报告。
3. ZRAM 初始配置为 64 MiB、LZ4。SQM 和 QoS 标记默认关闭。启用 SQM 前先填写实际上下行带宽，保留 WAN 口和 `nss-edma.qos` 脚本。Pro 默认禁用 usteer，需要漫游时再从启动项启用并配置无线网络。
4. 使用 PassWall 后请分别验证直连、代理、DNS 和 IPv6 的路径。端口排除不能覆盖所有分流策略。

Use the Redmi AX3000 NSS development workflow for manual CI builds.
The upstream release workflow uses different settings. No package repository
has been published for this build. Keep the APKs matching your kernel.

The target is xiaomi_cr8806, with LAN 192.168.9.1 on first boot, NSS 12.2
LOW, the existing 8 MiB NSS region and a 1008 MHz pbuf CPU limit.
The IPQ5018 board files wrap the original 24.10 board IDs 16 and 36
from commit 0bd835bfcc in the Quens Xiaomi-CR8806 variant header.
S09redmi-bdf selects them via bdata before Wi-Fi module loading.

**Do not flash these experimental images on a production router.** Verify the
stock partition table, ART, bdata, U-Boot environment and recovery access first.
Never use the single-rootfs ubootmod profile here. The original ImmortalWrt
upgrader accepts UBI, while this branch checks a device-specific sysupgrade
tar with metadata. Cross-version config restore and initial migration are
unverified. Test both slots, boot confirmation and failed-boot recovery on
hardware before use. Verify BDF selection, RSSI, DHCP, wireless and wired NSS
counters, IPv6, DNS and PassWall routing after rule updates. Validate memory
under concurrent traffic. The simulations only check shell control flow.

---

# OpenWrt with NSS hardware offload for IPQ50xx (IPQ5018)

This is OpenWrt main with Qualcomm NSS hardware offload for IPQ5018
routers. The NSS firmware runs on top of the upstream `stmmac` ethernet
driver on kernel 6.18, and the switch keeps its DSA driver. It does not use
the out-of-tree `qca-nss-dp` and `qca-ssdk` drivers.

Offloaded: IPv4 NAT and routing through ECM, PPPoE, 802.1Q VLAN and
VLAN-aware bridges, the NSS qdiscs for SQM, and ath11k Wi-Fi offload. It is
validated on the GL.iNet GL-B3000 and the TP-Link Archer AX55 v1, and users
run it on more IPQ5018 boards.

Everything else is in **[README.ipq50xx.md](README.ipq50xx.md)**: what the
commits are, how to build, how the plane comes up, the two topologies, the
support matrix, the boards, and how to port another IPQ5018 board.

- Prebuilt images are on the
  [Releases page](https://github.com/kuncy7/openwrt-nss-edma/releases).
- The NSS packages (driver, ECM, qdiscs, firmware) are in the
  [kuncy7/nss-packages](https://github.com/kuncy7/nss-packages/tree/ipq50xx-rebase)
  feed, branch `ipq50xx-rebase`. `feeds.conf.default` already names it.
- Discussion and test reports are in the
  [forum thread](https://forum.openwrt.org/t/ipq5018-nss-offload-on-kernel-6-18-with-the-upstream-ethernet-stack-gl-b3000/253014).

## Where this tree comes from

The tree is a fork of Julius Bairaktaris's `nss-edma-rework`: OpenWrt main
with the vendor NSS stack (`qca-nss-drv`, ECM, the NSS qdiscs, ath11k
offload) on the upstream `qca_edma` and `qca_ppe` drivers of IPQ807x and
IPQ60xx. The IPQ5018 port is layered on it. The idea is the same, the
ethernet driver and the glue module are different.

In October 2026 that project became
[PPE-NSS](https://github.com/JuliusBairaktaris/openwrt-ppe-nss): NSS offload
without the vendor stack, with the wired traffic in the hardware PPE. Its
vendor-stack line is archived. IPQ5018 has no PPE, and its wired
acceleration is the NSS firmware itself, so this branch stays on the vendor
stack and carries that line by itself from here on. There is no upstream of
it left to sync with. The base is `nss-edma-rework` as it was archived under
the `vendor-nss-archive` tag, which sits on OpenWrt main of 9 October 2026.

The IPQ807x and IPQ60xx parts of that line are still in the tree as they
were, but nothing here builds or tests them. For those SoCs use
[openwrt-ppe-nss](https://github.com/JuliusBairaktaris/openwrt-ppe-nss).

## Branches

| Branch | What |
|---|---|
| `c3po-tag-8021q` | The default branch. Pull requests go here. |
| `ipq50xx-rebase` | Frozen on 2026-09-17. It proved that the offload works with the upstream ethernet driver. |
| `ipq50xx-nss` | Archive of the series before the rebase. |
| `julius-archive/vendor-nss-archive` | The base of the default branch: `nss-edma-rework` at its `vendor-nss-archive` tag. |
| `julius-archive/nss-edma-rework` | The final state of `nss-edma-rework`, with its archive notice. |
| `julius-archive/nss-edma-7.3-vendor-20261011` | The vendor stack with the 7.3 testing kernel. |

The feed has the matching branches (`julius-archive/vendor-nss-archive`,
`julius-archive/edma-nss`, `julius-archive/edma-nss-7.3-feed-20261011`) and
a copy of the pinned source archives in its `nss-source-tarballs` release.
[kuncy7/mac80211-nss-staging](https://github.com/kuncy7/mac80211-nss-staging)
is a fork of the repository the mac80211 NSS patch series was exported
from. The `julius-archive` branches are kept as they were and take no
changes.

## Building

```sh
git clone https://github.com/kuncy7/openwrt-nss-edma.git
cd openwrt-nss-edma
./scripts/feeds update -a && ./scripts/feeds install -a
make menuconfig   # qualcommax/ipq50xx, nss-tools-dwmac as <*>
make -j$(nproc)
```

The *Quick start* section of [README.ipq50xx.md](README.ipq50xx.md) has the
details and the checks worth doing on a fresh image.

## Acknowledgements

- [Julius Bairaktaris](https://github.com/JuliusBairaktaris) for the tree
  this is layered on, and for the idea of running NSS on the upstream
  drivers. His work can be supported through
  [GitHub Sponsors](https://github.com/sponsors/JuliusBairaktaris) or
  [PayPal](https://paypal.me/JuliusBairaktaris).
- [George Moussalem](https://github.com/georgemoussalem) for the ipq50xx
  target and the upstream stmmac and uniphy conversion.
- [Robert Marko (robimarko)](https://github.com/robimarko) for maintaining the
  OpenWrt qualcommax target.
- [qosmio](https://github.com/qosmio/openwrt-ipq) for the NSS packaging and
  firmware tarballs the feed builds on.
- Qualcomm and CodeLinaro for the open-source NSS host components.

The people who tested, reported and contributed boards are named in
[README.ipq50xx.md](README.ipq50xx.md).

## License

GPL-2.0, see [LICENSE](LICENSE). The NSS components keep their upstream
licenses.
