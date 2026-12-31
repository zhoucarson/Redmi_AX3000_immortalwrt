# Redmi AX3000 刷机教程与注意事项

2026-12-31 固件包 · Stable / NSS Lite / NSS Pro · 原厂双分区

> **先确认主板、启动布局和当前系统，再选文件。** 本包面向 Redmi AX3000（RA81 / M81）及已确认的 CR880x A 版（M79A）。M79B、CR881x、AX3000T、改版单分区、116.5 / 117.5 MiB 大分区或无法确认硬件的设备，请停止。不要按论坛大分区教程写 U-Boot 或分区表。

本包已完成编译、镜像校验与静态检查。双分区切换只做过脚本模拟，首次写入、跨系统迁移、自动回退、无线和 NSS 性能均未实机验证。没有恢复条件时，请保留当前可用系统。

## 1. 按当前系统选择路线

| 现在运行的系统 | 想安装的版本 | 选择文件与操作 |
|---|---|---|
| 小米原厂系统，原厂双分区 | 首次安装 | 建议先装 Stable。读完第 2、3 节，按第 4 节确认安装条件。原厂网页不可直接上传本包镜像 |
| 本项目 Stable，板名为 `redmi,ax3000` | Stable | 用 `stable/` 下的 `factory.ubi`，按第 5 节操作 |
| 本项目 NSS Lite 或 Pro，板名为 `xiaomi,cr8806` | 同系列升级或 Lite ↔ Pro | 用**目标目录**中的 `sysupgrade.bin`，按第 5 节操作。切换时不保留配置 |
| Stable ↔ NSS，或从其他 OpenWrt 分支迁入 | 另一系列 | 先读第 6 节。没有验证过的直接升级路径，不能通过强制升级解决 |
| 已换引导程序、改过分区或当前系统不明 | 任意 | 先核对引导程序、分区表及原始备份，不执行写入 |

**版本怎么选？** Stable 延续 ImmortalWrt 24.10 和 PassWall。Lite 适合先测无线与 NSS，不含代理。Pro 另含 PassWall、Xray、usteer、DDNS 和 LED 控制。两版 NSS 共用设备标识，系统校验无法帮你区分 Lite 与 Pro。

### 文件对照

以下路径均相对 `20261231` 目录。表中最后一列仅用于快速辨认，刷写前要核对完整 SHA256。

| 版本及用途 | 相对路径 | 精确字节数 | SHA256 前 12 位 |
|---|---|---:|---|
| Stable · 安装及本项目升级 | `stable/immortalwrt-qualcommax-ipq50xx-redmi_ax3000-squashfs-factory.ubi` | 27262976 | `7fca3136b7dd` |
| Lite · NSS 升级 | `nss-lite/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-sysupgrade.bin` | 18872585 | `51591ff3ecb4` |
| Pro · NSS 升级 | `nss-pro/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-sysupgrade.bin` | 29716745 | `461323eadeab` |
| Lite · 底层安装 | `nss-lite/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-factory.ubi` | 19922944 | `b126696245e3` |
| Pro · 底层安装 | `nss-pro/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-factory.ubi` | 31064064 | `601c5981fc2e` |

NSS 的 `factory.ubi` 留给确认兼容的底层安装或恢复流程。不要把它当作 NSS 在线升级包。不要把两个目录的同名文件放在一起，也不要使用 `.manifest`、`.config`、校验文件或整个压缩包刷机。

## 2. 接线、识别设备和备份

1. 先把教程、镜像、`SHA256SUMS`、对应机型原厂恢复固件和恢复工具保存到电脑。确保有恢复通道、稳定电源和另一台能上网的设备。
2. 电脑网线直连路由器 **LAN**，暂时断开 WAN、其他网线、电脑 Wi-Fi 和 VPN。使用当前网关登录。Windows 可用 `ipconfig` 查看以太网默认网关。不要把编译服务器当路由器。
3. 看底部标签和主板版本。CR8806、CR8808、CR8809 的名称不能单独证明是 A 版。标有 Ver:B 或确认是 YT9215S 交换机的设备不适用。刷过第三方固件后，软件显示的型号只能作辅助判断。
4. 有路由器终端权限时，先执行下列只读命令并将输出存到电脑。原厂系统可能没有 `ubus` 或 `fw_printenv`，此时按第 4 节核对，不能自行猜分区。

```sh
cat /proc/mtd
cat /proc/cmdline
cat /tmp/sysinfo/board_name
ubus call system board
df -h /tmp
free
fw_printenv flag_last_success flag_ota_reboot flag_boot_success
```

| 检查项 | 继续条件 |
|---|---|
| 分区表 | 同时存在独立的 `"rootfs"` 和 `"rootfs_1"`。不要把 `rootfs_data` 当作第二槽 |
| 启动参数 | 仅出现一个明确的 `ubi.mtd=rootfs` 或 `ubi.mtd=rootfs_1`。数字、重复、缺失或其他格式都先停 |
| 当前槽与目标槽 | 当前为 `rootfs` 时，下一次升级写 `rootfs_1`；当前为 `rootfs_1` 时写 `rootfs`。**备用槽原内容会被覆盖** |
| 可用空间 | `/tmp` 需容纳镜像并留出运行内存。分区容量也要足够，`/proc/mtd` 的 size 是十六进制字节，还需考虑 NAND 坏块和 UBI 开销 |
| 启动环境 | 本项目固件执行 `fw_printenv >/dev/null` 应成功。出现 CRC 错误、读不到环境、仍有待确认 OTA 或不确定当前槽时先停 |

**备份到电脑后再继续。** 在 LuCI 的「系统 → 备份 / 升级」生成并下载配置备份。另存宽带账号、VLAN、静态租约、Wi-Fi、代理及 DNS 规则。备份含密钥和密码，请离线保管。

配置备份不含完整 NAND。首次改装前，使用与板型匹配的备份工具保存分区表、引导环境、ART、bdata 和原厂系统，核对备份大小、散列及可恢复性。不要复制其他路由器的 ART、MAC 或引导环境。只把备份留在路由器 `/tmp` 会在重启后丢失。

## 3. 在电脑校验镜像

Windows 在 `20261231` 目录打开 PowerShell，运行下面的只读检查。它会核对根目录清单中的 5 个文件，缺失或不匹配时停止。

```powershell
$entries = Get-Content -LiteralPath .\SHA256SUMS
if ($entries.Count -ne 5) { throw "Expected 5 images" }
foreach ($entry in $entries) {
    if ($entry -notmatch '^([0-9a-fA-F]{64}) [*](.+)$') { throw "Bad checksum entry" }
    $expected = $Matches[1]
    $file = $Matches[2]
    $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256 -ErrorAction Stop).Hash
    if ($actual -ne $expected) { throw "SHA256 mismatch - $file" }
    Write-Output "OK  $file"
}
```

Linux 在同一目录执行 `sha256sum -c SHA256SUMS`。只拿到单个文件时，用 `Get-FileHash -Algorithm SHA256 -LiteralPath '文件路径'` 核对文末对应的 64 位摘要。校验能发现文件损坏，不能判断主板和引导是否兼容。

## 4. 小米原厂系统首次安装

> **本节只针对确认保留原厂双槽的设备。** 首次写入会改变设备启动状态。没有可靠的原厂恢复路径、不能识别当前槽，或只有原厂管理网页时，请停在这里。不要试刷其他型号固件。

本项目沿用 [hzyitc 的机型安装说明](https://github.com/hzyitc/openwrt-redmi-ax3000#how-to-install)。该说明演示的是上游镜像。本包的 Stable 首刷尚未在实机验证。下面列出如何核对和使用这条路线，避免照抄固定分区号。

1. 到[小米路由器下载页](https://www.miwifi.com/miwifi_download.html)准备与设备完全匹配的原厂固件。确认能使用原厂恢复工具或原厂 UART / TFTP 恢复方式。恢复操作本身可能清除配置。
2. **已有原厂系统管理员终端**时，用第 2 节的分区表和启动参数核对当前槽。上游原厂系统示例以 `mtd18=rootfs`、`mtd19=rootfs_1` 为前提。任一映射不同就不要使用该示例。将本包 Stable 的完整 `.ubi` 上传到 `/tmp`，再次校验 SHA256。
3. 对照上游「Use miwifi」小节，只选择与当前启动槽相符的一支，将示例镜像名换成刚校验的 Stable 文件。仅格式化并写入**另一槽**。先单独确认写入成功，再按同一分支设置并提交目标槽的启动标志。写入报错时不要继续设置标志或重启，保存日志。
4. **已有原厂 U-Boot 串口控制台**时，可改走上游「Use U-boot」小节。电脑仅连接 LAN，TFTP 根目录放入已校验的 Stable 镜像。按上游设置临时地址，先下载到 RAM，核对传输字节数与本表一致。只执行与备用槽相符的一组写入和启动设置，成功后重启。不要同时执行两组，也不要重复第 3 步。
5. 无论采用哪条路线，重启后转第 7 节。使用本项目固件后，后续升级应走第 5 节。无需为了 NSS 或增加可用内存改写 U-Boot、MIBIB 或单分区布局。

## 5. 已运行本项目固件时升级

### 方法 A · LuCI 网页

1. 核对第 1 节的当前系统、目标版本与目录，在「系统 → 备份 / 升级」中选择刷写新固件。已有配置先下载备份。
2. Stable 升 Stable 选择 `stable` 的 UBI。NSS 升 NSS 选择目标版本的 BIN。确认浏览器没有自动选中另一个目录的同名文件。
3. 等待检查完成，核对大小、摘要和提示。建议取消「保留配置」，尤其是 Lite 与 Pro 互换时。准备手工重新配置联网和无线。
4. 出现型号不符、校验失败、空间不足或要求强制刷写时取消。Stable 的 UBI 可能没有通用固件元数据，仍须当前平台检查通过。**不要勾选强制刷写**。
5. 只确认一次。写入期间保持供电和网线连接，不按 Reset、不重复提交。网页断开属于重启过程的一部分。若网页已进入写入，不要再执行下面的 SSH 方法。

### 方法 B · SSH 命令行

仅限当前系统与目标镜像符合第 1 节对应关系。以下示例是 **NSS Lite → NSS Pro**。前提是电脑在固件包根目录，路由器当前地址确实是 `192.168.9.1`。其他情况先替换当前 IP 及文件名。

**电脑端**用 SCP 上传。旧版 Dropbear 可能没有 SFTP，OpenSSH 的 `-O` 使用传统 SCP。

```powershell
scp -O .\nss-pro\openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-sysupgrade.bin root@192.168.9.1:/tmp/ax3000.bin
ssh root@192.168.9.1
```

**路由器端**先只做校验。文件摘要必须和文末 Pro BIN 一致，`sysupgrade -T` 只测试镜像。检查不到备用槽、环境异常或退出码非零就停止。

```sh
sha256sum /tmp/ax3000.bin
sysupgrade -T /tmp/ax3000.bin
echo $?
```

确认摘要一致、上一步退出码为 `0`、备份已下载且接受清空配置后，才执行下面这一行。它会写入另一槽并重启。

```sh
sysupgrade -n /tmp/ax3000.bin
```

- **Pro → Lite**：把电脑端路径换成 `nss-lite` 下的 BIN，按 Lite BIN 的摘要核对。原先的 PassWall 服务和 Xray 不会出现在 Lite 中。
- **Stable → Stable**：上传 `stable` 目录里的 UBI，远端路径统一改为 `/tmp/ax3000.ubi`，依次执行 `sha256sum /tmp/ax3000.ubi`、`sysupgrade -T /tmp/ax3000.ubi` 并检查退出码。通过所有检查后才运行 `sysupgrade -n /tmp/ax3000.ubi`。
- `-n` 表示不保留配置。不要添加 `-F`。测试通过不能证明实机一定能启动，尤其是 Stable 对 UBI 的检查无法区分所有同类镜像。

## 6. Stable 与 NSS 跨系列迁移

Stable 识别 `redmi,ax3000`，升级程序处理 UBI。NSS 识别 `xiaomi,cr8806`，升级程序检查目标设备元数据和专用的 sysupgrade 归档。**决定接受哪种格式的是当前系统。**

- **Stable → NSS**：不要把 NSS BIN 交给 Stable。Stable 对 UBI 的检查较宽松，即使 NSS UBI 被接受，也不能证明可安全迁移。
- **NSS → Stable**：不要把 Stable UBI 改名为 BIN，也不要关闭 NSS 的设备校验。
- 这两条路线均未实机验证。需要切换时，应先确认备用槽里是否仍有可启动的目标系统及已验证的选槽方法。否则走该机型的原厂恢复流程，再评估首次安装条件。本教程没有提供可直接执行的原厂到 NSS 首刷指令。
- 不要跨系列恢复整个备份。Stable 用 OPKG，NSS 用 APK。Lite 与 Pro 内核版本号相同，但模块构建标识不同，不能混装内核包。

## 7. 首次启动与验收

1. 等系统完成初始化。电脑网卡恢复自动获取地址，重新插拔网线或续租 DHCP。新配置默认访问 [192.168.9.1](http://192.168.9.1)，账号 `root`。若保留了配置，以实际网关为准。首次登录先设置强密码，再接 WAN。
2. 如果未获得地址，临时把电脑设为 `192.168.9.2/24`，网关和 DNS 留空，单线连接 LAN。确认上级网络没有占用同一网段。完成后恢复自动获取。
3. 检查系统版本、当前槽和两个频段。手工配置正确的无线地区、SSID 和密码，先验证普通上网，再启用分流、漫游和限速。
4. 对于本项目升级脚本触发的切槽，检查当前槽是否与升级前相反。启动确认完成后，预期 `flag_ota_reboot=0`、`flag_boot_success=1`，`flag_last_success` 对应当前槽（`rootfs` 为 0，`rootfs_1` 为 1）。不符合时先保存日志，不要手改标志。

```sh
cat /etc/openwrt_release
cat /proc/cmdline
fw_printenv flag_last_success flag_ota_reboot flag_boot_success
df -h /overlay
free
```

### 仅 NSS Lite 与 NSS Pro

在「系统 → AX3000」检查当前 BDF、NSS 和 CPU 设置。保持默认 1008 MHz。建议先保留 BDF 自动识别，M81 对应 EPA b24，M79A 对应 IPA b10。这里使用本地板级数据，未验证其与论坛定制文件等效。

```sh
cr880x-bdf status
logread -e cr880x-bdf
cat /proc/swaps
nss-status
cat /sys/kernel/debug/ecm/ecm_nss_ipv4/tcp_accelerated_count
```

- 无线异常时先查看日志。要撤销手工选择，执行 `cr880x-bdf auto`；要固定为仓库默认数据，执行 `cr880x-bdf default`。二选一，正常重启后再查状态。不要覆盖 ART。
- 新配置的 ZRAM 目标为 64 MiB、LZ4。客户端发起持续直连 IPv4 TCP 下载时，检查「状态」中的 NSS 连接计数。空闲、代理或不符合加速条件的连接可能显示为零。不要同时启用普通 nftables 流量卸载。
- SQM 与 NSS QoS 标记默认关闭。先测速，再按宽带实际上下行填写速率。Pro 另需检查 PassWall 直连、代理、DNS、IPv6；需要漫游时再启用 usteer。

## 8. 异常处理与回退

| 现象 | 先做什么 |
|---|---|
| 检查失败或提示强刷 | 停止，重新核对当前板名、分区布局、镜像目录、剩余空间和哈希。不要绕过检查 |
| 写入中网页或 SSH 断开 | 等待启动完成，观察网口和串口日志。不要反复重启、断电或按 Reset |
| 管理页打不开 | 查以太网网关，按第 7 节直连，核对旧地址和新地址。SSH 主机密钥变化先确认设备身份 |
| 启动后仍是旧系统 | 可能已回退。记录 `/proc/cmdline`、`/proc/mtd`、启动标志和 `logread`，不要立刻再刷 |
| 能登录但无线或加速异常 | 先有线登录。恢复默认 BDF，或在 AX3000 页面关闭无线加速后重启。一次只改一项 |
| 无法启动、持续重启 | 不要盲写分区。原厂引导仍在时，用对应型号的原厂恢复工具或 UART/TFTP 诊断。改版引导要按其专用恢复说明处理 |

**双槽不能保证自动救砖。** 一次成功升级会覆盖原备用槽，再刷一次可能把最后可用的旧系统也覆盖。新系统即使无线不可用，也可能已经完成启动确认。恢复出厂设置只清理配置，不能恢复被覆盖的固件或分区表。

## 附录 · 五个镜像的 SHA256

```text
b126696245e39adbd1c0a1dbb019024dd50782fdc0deb8edb5d17b508928686e *nss-lite/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-factory.ubi
601c5981fc2e7c16d107aa3b4054663d63d1f0b0400a1171e5f7c7188bbac987 *nss-pro/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-factory.ubi
7fca3136b7dd0100b4fb03f04dc221b3e2d26dd754814b01f0138e6b9eea6f2f *stable/immortalwrt-qualcommax-ipq50xx-redmi_ax3000-squashfs-factory.ubi
51591ff3ecb40f4d3031835f9649ecd3c422f0e9c4f95bbf251a3cb34ce22e82 *nss-lite/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-sysupgrade.bin
461323eadeab52fef474449d46b873bf7115c45a69e58c3605a3a224830f2804 *nss-pro/openwrt-qualcommax-ipq50xx-xiaomi_cr8806-squashfs-sysupgrade.bin
```

### 依据与适用范围

- [上游 Redmi AX3000 原厂安装与恢复说明](https://github.com/hzyitc/openwrt-redmi-ax3000#how-to-install)及[小米官方固件下载](https://www.miwifi.com/miwifi_download.html)。
- 本地 Stable `3bee25a83c` 的 `mi_dualboot.sh`、`platform.sh` 和 `uboot_env`。本地 NSS `a3a2c0325f` 的 `platform.sh`、`bootcount` 和 `cr880x-bdf`。文件名、字节数和摘要仅对应本次发布目录，重新编译后须使用新清单。
