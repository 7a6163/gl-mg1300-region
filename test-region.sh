#!/bin/sh
# Test mg1300-region.sh against fake router files; no device is touched.
# Run on your computer: sh test-region.sh
set -eu
# Never run this on a router: if a path substitution failed, fake data would be
# written to the real factory partition
[ ! -e /etc/openwrt_release ] && [ ! -e /tmp/sysinfo/board_name ] ||
    { echo "do not run this test on the router" >&2; exit 1; }
here=$(cd "$(dirname "$0")" && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
dt=$T/sys/firmware/devicetree/base/gl_hw/factory_data/country_code
mkdir -p "$T/sysinfo" "$T/proc/gl-hw-info" "${dt%/*}" "$T/root"

reset() {
    echo glinet,gl-mg1300 > "$T/sysinfo/board_name"
    echo 'mtd2: 00010000 00010000 "factory"' > "$T/proc/mtd"
    printf 'factory\0000x4088\000' > "$dt"
    echo CN > "$T/proc/gl-hw-info/country_code"
    head -c 65536 /dev/urandom > "$T/orig"
    printf CN | dd of="$T/orig" bs=1 seek=16520 conv=notrunc 2>/dev/null
    cp "$T/orig" "$T/mtd2"
    rm -f "$T"/root/*
    stub="cp \"\$2\" $T/mtd2"
}
run() {
    { echo "mtd() { $stub; }"
      sed -e "s#/dev/mtd2#$T/mtd2#g" -e "s#/proc/#$T/proc/#g" -e "s#/sys/#$T/sys/#g" \
          -e "s#/tmp/sysinfo#$T/sysinfo#g" -e "s#/root/#$T/root/#g" "$here/mg1300-region.sh"
    } > "$T/under-test.sh"
    sh "$T/under-test.sh" "$@" > "$T/out" 2>&1
}
fail() { echo "FAIL: $1"; cat "$T/out"; exit 1; }
untouched() { cmp -s "$T/orig" "$T/mtd2" || fail "$1: factory was modified"; }
refused() { ! run "$2" --write || fail "$1: should have been refused"; untouched "$1"; }

reset; run US || fail "dry run"; untouched "dry run"
reset; run US --write || fail "write"
[ "$(cmp -l "$T/orig" "$T/mtd2" | awk '{printf "%s ", $1}')" = "16521 16522 " ] || fail "only those two bytes change"
[ "$(dd if="$T/mtd2" bs=1 skip=16520 count=2 2>/dev/null)" = US ] || fail "written code"
cmp -s "$T/orig" "$T/root/factory-CN.bin" || fail "backup"
! run DE --write || fail "second change before reboot"
reset; run CN --write || fail "same code"; untouched "same code"
reset; refused "lowercase" us
reset; echo glinet,gl-mt3000 > "$T/sysinfo/board_name"; refused "wrong model" US
reset; printf 'factory\0000x88\000' > "$dt"; refused "wrong offset" US
reset; echo DE > "$T/proc/gl-hw-info/country_code"; refused "system disagrees" US
reset; echo other > "$T/root/factory-CN.bin"; refused "different old backup" US
reset; stub='return 1'; refused "write fails" US; grep -q 'DO NOT REBOOT' "$T/out" || fail "write failure hint"
reset; stub=:; refused "read-back mismatch" US; grep -q 'DO NOT REBOOT' "$T/out" || fail "mismatch hint"
echo "all tests passed"
