#!/bin/bash
# Exercise the platform functions without accessing MTD or the real environment.
set -eo pipefail
base=target/linux/qualcommax/ipq50xx/base-files
source <(sed -n '/^cr8806_current_slot()/,/^platform_check_image()/p' "$base/lib/upgrade/platform.sh" | sed '$d')
source <(sed '/^[[:space:]]*\. \/lib\//d' "$base/etc/init.d/bootcount")
cat() {
    case "$1" in
        /proc/cmdline) echo "$cmdline" ;;
        /sys/class/mtd/mtd17/size) echo "$mock_capacity" ;;
        *) return 1 ;;
    esac
}
mock_capacity=1048576
board_name() { echo xiaomi,cr8806; }
rootfs_type() { echo squashfs; }
fw_printenv() { echo 1; }
fw_setenv() { env_update=$(command cat); }
find_mtd_index() { echo 17; }
nand_upgrade_tar() { flashed=$CI_UBIPART; [[ $failure != write ]]; }
nand_find_ubi() { echo ubi1; }
nand_find_volume() {
    if [[ $2 == kernel ]]; then echo ubi1_0
    elif [[ $failure != volume ]]; then echo ubi1_1
    fi
}
nand_do_restore_config() { [[ $failure != restore ]]; }
sync() { :; }

for slot in 0 1; do
    partitions=(rootfs rootfs_1)
    cmdline="ubi.mtd=${partitions[slot]}"
    failure=
    cr8806_upgrade "$0"
    [[ $flashed == "${partitions[1-slot]}" && $env_update == *"flag_last_success $slot"* &&
       $env_update == *"flag_ota_reboot 1"* ]]
    cmdline="ubi.mtd=$flashed"
    boot
    [[ $env_update == *"flag_last_success $((1-slot))"* && $env_update == *"flag_boot_success 1"* ]]
done
for failure in write volume restore; do
    env_update=
    if cr8806_upgrade "$0"; then exit 1; fi
    [[ -z $env_update ]]
done
flashed=
mock_capacity=1
if cr8806_upgrade "$0"; then exit 1; fi
[[ -z $flashed ]]
mock_capacity=1048576
for cmdline in '' ubi.mtd=other 'ubi.mtd=rootfs ubi.mtd=rootfs_1'; do
    flashed=
    if cr8806_upgrade "$0"; then exit 1; fi
    [[ -z $flashed ]]
done
echo 'Dual boot simulation passed'

# Check actual UBI writer error propagation with no real device access.
(
    source <(sed -n '/^nand_upgrade_tar()/,/^}/p' package/base-files/files/lib/upgrade/nand.sh)
    CI_KERNPART=kernel
    CI_ROOTPART=rootfs
    CI_SKIP_KERNEL_MTD=1
    CI_UBIPART=rootfs_1
    identify_tar() { echo squashfs; }
    nand_upgrade_prepare_ubi() { :; }
    tar() {
        if [[ $1 == tf ]]; then echo sysupgrade-xiaomi_cr8806/
        else echo data
        fi
    }
    ubiupdatevol() { command cat >/dev/null; [[ $1 != "$failed_device" ]]; }
    failure=
    for failed_device in /dev/ubi1_0 /dev/ubi1_1; do
        if nand_upgrade_tar /dev/null true; then exit 1; fi
    done
    failed_device=
    nand_upgrade_tar /dev/null true
)
echo 'UBI write failure simulation passed'
