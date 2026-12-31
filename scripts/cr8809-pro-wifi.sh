#!/bin/sh
. /lib/functions/uci-defaults.sh

board_config_update
ucidef_set_country CN
ucidef_set_wireless 2g OpenWrt_2.4G none
ucidef_set_wireless 5g OpenWrt_5G none
board_config_flush
