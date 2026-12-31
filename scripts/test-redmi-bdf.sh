#!/bin/bash
set -euo pipefail
# Isolate all firmware writes and substitute the boot environment.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp package/firmware/ipq-wifi/files/board-xiaomi_cr8806.ipq5018 "$tmp/board-2.bin"
cp files/lib/firmware/ath11k/IPQ5018/hw1.0/board-redmi-*.bin "$tmp/"
sed -e '/^\. \/lib\/functions.sh/d' -e 's|^dir=.*|dir=$tmp|' \
    -e 's|^state=.*|state=$tmp/state|' -e 's|original=/rom$board|original=$tmp/original|' \
    files/usr/sbin/cr880x-bdf > "$tmp/cli"
cp "$tmp/board-2.bin" "$tmp/original"
board_name() { echo xiaomi,cr8806; }
find_mtd_part() { [[ $1 == bdata ]] && echo "$tmp/data"; }
logger() { :; }
mount() {
    [[ $1 == -o && $2 == bind && $4 == "$tmp/board-2.bin" ]] || return 1
    echo "$3" > "$tmp/mounted"
    [[ ! -e "$tmp/fail" ]]
}
uci() {
    case "$1" in
    -q) [[ -e "$tmp/mode" ]] && cat "$tmp/mode" ;;
    set) echo "${2#*=}" > "$tmp/mode" ;;
    commit) [[ $2 == redmi ]] ;;
    *) return 1 ;;
    esac
}
run_cli() ( source "$tmp/cli" "$@" )
check() {
    rm -f "$tmp/state" "$tmp/mounted"
    printf '%b' "$2" > "$tmp/data"
    run_cli boot
    [[ $(cat "$tmp/state") == "$1" ]]
    case "$1" in
    m81) grep -Fqx "$tmp/board-redmi-36.bin" "$tmp/mounted" ;;
    m79a) grep -Fqx "$tmp/board-redmi-16.bin" "$tmp/mounted" ;;
    default) [[ ! -e "$tmp/mounted" || -e "$tmp/fail" ]] ;;
    esac
    cmp "$tmp/original" "$tmp/board-2.bin"
}
run_cli auto
check m81 'model=RA81\0board=M81\0wl_pa_type=epa\0'
check m81 'wl_pa_type=epa\0'
check m79a 'model=CR8809\0wl_pa_type=xpa\0'
check m79a 'board_id=M79A\0'
check m79a 'wl_pa_type=ipa\0'
check default 'board_name=M79B\0wl_pa_type=xpa\0'
check default 'model=RA81\0wl_pa_type=xpa\0'
check default 'model=CR8806\0'
check default ''
run_cli m81
check m81 ''
run_cli m79a
check m79a ''
run_cli default
if ln -sf board-redmi-16.bin "$tmp/board-2.bin" && [[ ! -L "$tmp/board-2.bin" ]]; then
    echo 'Test requires Linux symlinks' >&2
    exit 1
fi
check default 'wl_pa_type=epa\0'
run_cli auto
touch "$tmp/fail"
check default 'wl_pa_type=epa\0'
rm "$tmp/fail"
echo corrupted > "$tmp/board-redmi-36.bin"
check default 'wl_pa_type=epa\0'
run_cli status
if run_cli invalid; then exit 1; fi
echo 'BDF selection, fallback, integrity and override checks passed'
