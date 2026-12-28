#!/bin/sh
# 用假的路由器檔案測 mg1300-region.sh，不碰任何實機。在電腦上執行：sh test-region.sh
set -eu
# 路由器上絕對不能跑：替換一旦失手，假資料會寫進真的 factory
[ ! -e /proc/mtd ] || { echo "不要在路由器上跑這個測試" >&2; exit 1; }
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
untouched() { cmp -s "$T/orig" "$T/mtd2" || fail "$1：factory 被改了"; }
refused() { ! run "$2" --write || fail "$1：應該拒絕"; untouched "$1"; }

reset; run US || fail 試跑; untouched 試跑
reset; run US --write || fail 寫入
[ "$(cmp -l "$T/orig" "$T/mtd2" | awk '{printf "%s ", $1}')" = "16521 16522 " ] || fail 只改那兩個位元組
[ "$(dd if="$T/mtd2" bs=1 skip=16520 count=2 2>/dev/null)" = US ] || fail 寫入的區碼
cmp -s "$T/orig" "$T/root/factory-CN.bin" || fail 備份
! run DE --write || fail 沒重開就再改
reset; run CN --write || fail 相同區碼; untouched 相同區碼
reset; refused 小寫 us
reset; echo glinet,gl-mt3000 > "$T/sysinfo/board_name"; refused 型號不對 US
reset; printf 'factory\0000x88\000' > "$dt"; refused 位置不對 US
reset; echo DE > "$T/proc/gl-hw-info/country_code"; refused 系統回報不一致 US
reset; echo other > "$T/root/factory-CN.bin"; refused 舊備份不同 US
reset; stub='return 1'; refused 寫入失敗 US; grep -q 不要重開機 "$T/out" || fail 寫入失敗提示
reset; stub=:; refused 讀回不符 US; grep -q 不要重開機 "$T/out" || fail 讀回不符提示
echo "全部通過"
