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

configure() {
    make defconfig
    grep -Fx CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_redmi_ax3000=y .config
    grep -Fx CONFIG_PACKAGE_dnsmasq_full_nftset=y .config
    for p in "${packages[@]}"; do
        grep -Fx "CONFIG_PACKAGE_$p=y" .config
    done
}

verify() {
    local manifests=("$out"/*-ipq50xx-redmi_ax3000.manifest)
    local images=("$out"/*-ipq50xx-redmi_ax3000-squashfs-factory.ubi)
    [[ ${#manifests[@]} == 1 && -s ${manifests[0]} &&
       ${#images[@]} == 1 && -s ${images[0]} ]] || {
        echo 'Expected one Redmi AX3000 manifest and factory UBI' >&2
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
            mkdir -p "firmware/$1"
            cp .config "$out"/{*-ipq50xx-redmi_ax3000-squashfs-factory.ubi,*-ipq50xx-redmi_ax3000.manifest,sha256sums,*.buildinfo} "firmware/$1/"
        fi
        ;;
    *) exit 2 ;;
esac
