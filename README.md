ImmortalWrt For Redmi AX3000
============================

Known issue:
------------

- Same as [openwrt-redmi-ax3000](https://github.com/hzyitc/openwrt-redmi-ax3000)

Default login address: http://192.168.9.1 or http://immortalwrt.lan, username: __root__, password: _none_.

How to build (Ubuntu 24)
============
### Requirements
```bash
sudo bash -c 'bash <(curl -s https://build-scripts.immortalwrt.org/init_build_environment.sh)'
```

### Quickstart
```bash
# Clone this repository
git clone https://github.com/kmiit/Redmi_AX3000_immortalwrt
cd Redmi_AX3000_immortalwrt

# Build the tracked .config with Chinese LuCI, PassWall and Xray
bash build-local.sh
```

Use `bash build-passwall.sh` or `bash build-lan9.sh` to also export the
verified image, manifest, checksums and build metadata under
`firmware/passwall/` or `firmware/passwall-lan9/`. Both use the same
LAN address on a fresh install. CI adds SDK and distribution targets.

How To install
==============
[中文刷机教程与注意事项（Stable / NSS Lite / NSS Pro）](FLASHING.md)

> Please refer to https://github.com/hzyitc/openwrt-redmi-ax3000?tab=readme-ov-file#how-to-install


## Related Repositories
- [openwrt-redmi-ax3000](https://github.com/hzyitc/openwrt-redmi-ax3000)
- [ImmortalWrt](https://github.com/immortalwrt/immortalwrt)
- [LuCI Web Interface](https://github.com/immortalwrt/luci): Modern and modular interface to control the device via a web browser.
- [ImmortalWrt Packages](https://github.com/immortalwrt/packages): Community repository of ported packages.
- [OpenWrt Routing](https://github.com/openwrt/routing): Packages specifically focused on (mesh) routing.
- [OpenWrt Video](https://github.com/openwrt/video): Packages specifically focused on display servers and clients (Xorg and Wayland).
