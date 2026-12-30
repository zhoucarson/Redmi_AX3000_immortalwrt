#!/bin/bash
set -ex -o pipefail
trap 'echo $? >lan9.exit' EXIT
export LC_ALL=C SOURCE_DATE_EPOCH=1784213887 GOMAXPROCS=3
make defconfig
for p in luci-app-passwall luci-i18n-passwall-zh-cn xray-core luci; do grep -Fx "CONFIG_PACKAGE_$p=y" .config; done
grep -Fx CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_redmi_ax3000=y .config
make -j3 V=s
out=bin/targets/qualcommax/ipq50xx
for p in luci-app-passwall luci-i18n-passwall-zh-cn xray-core; do grep "^$p - " "$out"/*.manifest; done
(cd "$out" && grep 'factory.ubi$' sha256sums | sha256sum -c -)
mkdir -p firmware/passwall-lan9
cp .config "$out"/{*.ubi,*.manifest,sha256sums} firmware/passwall-lan9/
