#!/bin/bash
set -ex
trap 'echo $? > build.exit' EXIT
export LC_ALL=C SOURCE_DATE_EPOCH=1784213887
./scripts/feeds update -a || ./scripts/feeds update -a
./scripts/feeds install -a
make defconfig
grep -x CONFIG_PACKAGE_luci=y .config
grep -x CONFIG_TARGET_qualcommax_ipq50xx_DEVICE_redmi_ax3000=y .config
make -j3 V=s
