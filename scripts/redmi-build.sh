#!/bin/bash
set -euo pipefail
export LC_ALL=C SOURCE_DATE_EPOCH=1784213887 GOMAXPROCS=3
out=bin/targets/qualcommax/ipq50xx
packages=(luci luci-i18n-base-zh-cn luci-app-passwall luci-i18n-passwall-zh-cn
          xray-core dnsmasq-full firewall4 kmod-nft-tproxy)

install_feeds() (
    # feeds update refreshes .config before third-party packages are installed.
    local seed
    seed=$(mktemp .redmi-config.XXXXXX)
    mv .config "$seed"
    trap 'mv "$seed" .config' EXIT
    ./scripts/feeds update -a || ./scripts/feeds update -a
    ./scripts/feeds install -a
)

device=redmi_ax3000
case ${2:-default} in
    default) ;;
    cr8809-116m)
        device=xiaomi_cr8809-116m
        packages+=(zram-swap kmod-zram kmod-lib-lz4)
        ;;
    *) exit 2 ;;
esac

configure() {
    sed -i -E "/^# CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_(redmi_ax3000|xiaomi_cr8809-116m) is not set$/d
        /^CONFIG_TARGET_/s/DEVICE_(redmi_ax3000|xiaomi_cr8809-116m)/DEVICE_$device/" .config
    if [[ $device == xiaomi_cr8809-116m ]]; then
        sed -i -E '/^(# )?CONFIG_(PACKAGE_(zram-swap|kmod-zram|kmod-lib-lz4)|ZRAM_DEF_COMP_[A-Z0-9]+)(=| )/d' .config
        printf '%s\n' CONFIG_PACKAGE_zram-swap=y CONFIG_PACKAGE_kmod-zram=y \
            CONFIG_PACKAGE_kmod-lib-lz4=y CONFIG_ZRAM_DEF_COMP_LZ4=y >> .config
    fi
    make defconfig
    grep -Fx "CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_$device=y" .config
    grep -Fx CONFIG_PACKAGE_dnsmasq_full_nftset=y .config
    for p in "${packages[@]}"; do
        grep -Fx "CONFIG_PACKAGE_$p=y" .config
    done
}

verify() {
    local manifests=("$out"/*-ipq50xx-$device.manifest)
    local images=("$out"/*-ipq50xx-$device-squashfs-factory.ubi)
    [[ ${#manifests[@]} == 1 && -s ${manifests[0]} &&
       ${#images[@]} == 1 && -s ${images[0]} ]] || {
        echo 'Expected one device manifest and factory UBI' >&2
        return 1
    }
    for p in "${packages[@]}"; do
        grep "^$p - " "${manifests[0]}"
    done
    (cd "$out" && awk -v img="${images[0]##*/}" '$2==img || $2=="*"img' sha256sums | sha256sum -c -)
}

case "$1" in
    feeds) install_feeds ;;
    configure) configure ;;
    verify) verify ;;
    local|passwall|passwall-lan9)
        install_feeds
        configure
        make -j3 V=s
        verify
        if [[ $1 != local ]]; then
            if [[ $device == xiaomi_cr8809-116m ]]; then
                dest="firmware/$1-$device"
                mkdir -p "$dest"
                cp .config "$out"/{*-ipq50xx-$device-squashfs-factory.ubi,*-ipq50xx-$device-squashfs-sysupgrade.bin,*-ipq50xx-$device.manifest,*.buildinfo} "$dest/"
                (cd "$dest" && sha256sum -b .config *.ubi *.bin *.manifest *.buildinfo > sha256sums)
                exit
            fi
            mkdir -p "firmware/$1"
            cp .config "$out"/{*-ipq50xx-$device-squashfs-factory.ubi,*-ipq50xx-$device.manifest,sha256sums,*.buildinfo} "firmware/$1/"
        fi
        ;;
    *) exit 2 ;;
esac
