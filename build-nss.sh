#!/bin/bash
set -euo pipefail
export LC_ALL=C GOMAXPROCS=3
fragments=(scripts/redmi-nss.config)
packages=(nss-tools-dwmac kmod-qca-nss-ecm kmod-qca-dwmac-nss nss-firmware
          kmod-ath11k ipq-wifi-xiaomi_cr8806 luci-i18n-base-zh-cn wpad-openssl
          zram-swap kmod-zram luci-app-nss luci-i18n-nss-zh-cn luci-app-nssqos
          kmod-qca-nss-drv-qdisc kmod-qca-nss-drv-igs sqm-scripts-nss luci-app-sqm)
case ${1:-lite} in
    lite) variant=lite ;;
    pro|passwall)
        variant=pro
        fragments+=(scripts/redmi-passwall.config)
        packages+=(luci-app-passwall luci-i18n-passwall-zh-cn xray-core dnsmasq-full kmod-nft-tproxy
                   luci-app-usteer luci-app-ledoff luci-app-ddns)
        ;;
    *) echo 'Usage: bash build-nss.sh [lite|pro]' >&2; exit 2 ;;
esac

./scripts/feeds update -a
./scripts/feeds install -a
if [[ $variant == pro ]]; then
    ./scripts/feeds install -f -p passwall_packages xray-core
fi
cat "${fragments[@]}" > .config
make defconfig
while IFS= read -r option; do
    [[ $option == CONFIG_*=* ]] || continue
    grep -Fxq "$option" .config || { echo "Missing: $option" >&2; exit 1; }
done < <(cat "${fragments[@]}")
if grep -Eq '^CONFIG_(TARGET_MULTI_PROFILE|PACKAGE_ipq50xx-defaults)=y' .config; then
    echo 'Unexpected multi-device or upstream network defaults' >&2
    exit 1
fi
make -j3 V=s
dest="$PWD/firmware/nss-$variant"
config="$PWD/.config"
cd bin/targets/qualcommax/ipq50xx
manifest=(*-ipq50xx-xiaomi_cr8806.manifest)
[[ ${#manifest[@]} == 1 && -s ${manifest[0]} ]]
for p in "${packages[@]}"; do
    grep "^$p - " "${manifest[0]}"
done
if [[ $variant == lite ]] && grep -Eq '^(luci-app-passwall|xray-core) - ' "${manifest[0]}"; then
    echo 'Unexpected proxy package in Lite' >&2
    exit 1
fi
images=()
for suffix in factory.ubi sysupgrade.bin; do
    image=(*-ipq50xx-xiaomi_cr8806-squashfs-"$suffix")
    [[ ${#image[@]} == 1 && -s ${image[0]} ]]
    images+=("${image[0]}")
    awk -v img="${image[0]}" '$2==img || $2=="*"img' sha256sums | sha256sum -c -
done

mkdir -p "$dest"
cp "$config" "${images[@]}" "${manifest[0]}" *.buildinfo "$dest/"
(cd "$dest" && sha256sum -b "${images[@]}" "${manifest[0]}" *.buildinfo > sha256sums)
