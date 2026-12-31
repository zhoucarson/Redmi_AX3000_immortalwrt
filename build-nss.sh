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

device=xiaomi_cr8806
case ${2:-default} in
    default) ;;
    cr8809-116m) device=xiaomi_cr8809-116m ;;
    *) exit 2 ;;
esac
seed() {
    sed "s/DEVICE_xiaomi_cr8806=/DEVICE_$device=/" "${fragments[@]}"
}

./scripts/feeds update -a
./scripts/feeds install -a
if [[ $variant == pro ]]; then
    # -f overrides core packages, but cannot replace another feed's installed link.
    xray_links=(package/feeds/*/xray-core)
    if [[ ${#xray_links[@]} != 1 || ! ${xray_links[0]} -ef feeds/passwall_packages/xray-core ]]; then
        ./scripts/feeds uninstall xray-core
        ./scripts/feeds install -p passwall_packages xray-core
    fi
    [[ package/feeds/passwall_packages/xray-core -ef feeds/passwall_packages/xray-core ]]
    xray_min=$(sed -n 's/^local xray_min_version = "\([0-9.]*\)"$/\1/p' \
        package/feeds/passwall/luci-app-passwall/luasrc/passwall/util_xray.lua)
    [[ $xray_min =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Missing PassWall Xray minimum version' >&2; exit 1; }
fi
seed > .config
make defconfig
while IFS= read -r option; do
    [[ $option == CONFIG_*=* ]] || continue
    grep -Fxq "$option" .config || { echo "Missing: $option" >&2; exit 1; }
done < <(seed)
if grep -Eq '^CONFIG_(TARGET_MULTI_PROFILE|PACKAGE_ipq50xx-defaults)=y' .config; then
    echo 'Unexpected multi-device or upstream network defaults' >&2
    exit 1
fi
if [[ $variant == pro && $device == xiaomi_cr8809-116m ]]; then
    # Only this profile should ship open APs. Leave restored wireless configs intact.
    wifi_defaults="$PWD/files/etc/board.d/98-cr8809-wifi"
    ln scripts/cr8809-pro-wifi.sh "$wifi_defaults"
    trap 'rm -f "$wifi_defaults"' EXIT
    # Match the DDNS init script's enabled check without editing the pinned feed.
    ddns_hook="$PWD/files/etc/hotplug.d/iface/95-ddns"
    mkdir -p "$(dirname "$ddns_hook")"
    (set -C; : > "$ddns_hook")
    trap 'rm -f "$wifi_defaults" "$ddns_hook"' EXIT
    patch --batch --fuzz=0 -o - package/feeds/packages/ddns-scripts/files/etc/hotplug.d/iface/ddns \
        < scripts/cr8809-ddns-hotplug.patch > "$ddns_hook"
    # Apply before LuCI compiles its templates, then restore the pinned feeds.
    applied_patches=()
    cleanup_pro() {
        rm -f "$wifi_defaults" "$ddns_hook"
        local patch
        for patch in "${applied_patches[@]}"; do
            git -C "feeds/${patch%%-*}" apply -R "$PWD/scripts/cr8809-$patch.patch"
        done
    }
    trap cleanup_pro EXIT
    for patch in luci-web passwall-web passwall-reload; do
        git -C "feeds/${patch%%-*}" apply "$PWD/scripts/cr8809-$patch.patch"
        applied_patches=("$patch" "${applied_patches[@]}")
    done
fi
make -j3 V=s
if [[ $variant == pro && $device == xiaomi_cr8809-116m ]]; then
    cleanup_pro
    trap - EXIT
fi
dest="$PWD/firmware/nss-$variant"
[[ $device != xiaomi_cr8809-116m ]] || dest+="-$device"
config="$PWD/.config"
cd bin/targets/qualcommax/ipq50xx
manifest=(*-ipq50xx-$device.manifest)
[[ ${#manifest[@]} == 1 && -s ${manifest[0]} ]]
for p in "${packages[@]}"; do
    grep "^$p - " "${manifest[0]}"
done
if [[ $variant == pro ]]; then
    xray_version=$(awk '$1 == "xray-core" {print $3}' "${manifest[0]}")
    if [[ ! $xray_version =~ ^[0-9]+\.[0-9]+\.[0-9]+-r[0-9]+$ ]] ||
       ! printf '%s\n' "$xray_min" "${xray_version%-r*}" | sort -VC; then
        echo "PassWall requires Xray >= $xray_min, got $xray_version" >&2
        exit 1
    fi
fi
if [[ $variant == lite ]] && grep -Eq '^(luci-app-passwall|xray-core) - ' "${manifest[0]}"; then
    echo 'Unexpected proxy package in Lite' >&2
    exit 1
fi
images=()
for suffix in factory.ubi sysupgrade.bin; do
    image=(*-ipq50xx-$device-squashfs-"$suffix")
    [[ ${#image[@]} == 1 && -s ${image[0]} ]]
    images+=("${image[0]}")
    awk -v img="${image[0]}" '$2==img || $2=="*"img' sha256sums | sha256sum -c -
done

if [[ $device == xiaomi_cr8809-116m ]]; then
    python3 "$OLDPWD/scripts/test-cr8809-layout.py" "${images[@]}"
fi

mkdir -p "$dest"
cp "$config" "${images[@]}" "${manifest[0]}" *.buildinfo "$dest/"
(cd "$dest" && sha256sum -b .config "${images[@]}" "${manifest[0]}" *.buildinfo > sha256sums)
