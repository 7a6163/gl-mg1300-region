#!/bin/sh
# 改 GL-MG1300 的區碼：factory 分割區 0x4088 的兩個字母。在路由器上用 root 執行。
#   sh mg1300-region.sh US           試跑，不寫入
#   sh mg1300-region.sh US --write   備份後寫入，再讀回比對
set -eu
export LC_ALL=C   # 否則有些系統的 [A-Z] 會連小寫一起收

die() { echo "ERROR: $*" >&2; exit 1; }
new=${1:-}
case $new in [A-Z][A-Z]) ;; *) die "用法：sh mg1300-region.sh US [--write]" ;; esac

# 型號、分割區、韌體宣告的區碼位置，任一項對不上就停
[ "$(cat /tmp/sysinfo/board_name)" = glinet,gl-mg1300 ] || die "這不是 GL-MG1300"
grep -q '^mtd2: 00010000 00010000 "factory"$' /proc/mtd || die "factory 分割區跟預期不同"
pos=$(tr '\000' ' ' < /sys/firmware/devicetree/base/gl_hw/factory_data/country_code)
[ "$pos" = "factory 0x4088 " ] || die "韌體宣告的區碼位置不是 0x4088"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dd if=/dev/mtd2 of="$tmp/old" bs=65536 2>/dev/null
[ "$(wc -c < "$tmp/old")" -eq 65536 ] || die "factory 讀取不完整"

# 0x4088 = 16520。這裡讀到的要跟系統回報的一樣，才能確定位置沒錯
old=$(dd if="$tmp/old" bs=1 skip=16520 count=2 2>/dev/null)
[ "$old" = "$(cat /proc/gl-hw-info/country_code)" ] || die "快閃上的區碼跟系統回報的不同（改過還沒重開？）"
[ "$old" != "$new" ] || { echo "已經是 ${new}，不用改"; exit 0; }

# 新映像 = 前段 + 新區碼 + 後段，跟原本最多只能差兩個位元組
{ head -c 16520 "$tmp/old"; printf %s "$new"; tail -c +16523 "$tmp/old"; } > "$tmp/new"
[ "$(wc -c < "$tmp/new")" -eq 65536 ] || die "新映像大小不對"
[ "$(cmp -l "$tmp/old" "$tmp/new" | wc -l)" -le 2 ] || die "改到了區碼以外的地方"
echo "0x4088: $old -> $new"
[ "${2:-}" = --write ] || { echo "試跑完成，沒有寫入。確認後加上 --write"; exit 0; }

bak=/root/factory-$old.bin
[ -e "$bak" ] || cp "$tmp/old" "$bak"
cmp -s "$tmp/old" "$bak" || die "$bak 已存在且內容不同，先把它移走"
sync

restore="不要重開機。還原：mtd write $bak factory"
mtd write "$tmp/new" factory || die "寫入失敗，$restore"
dd if=/dev/mtd2 of="$tmp/check" bs=65536 2>/dev/null
cmp -s "$tmp/new" "$tmp/check" || die "讀回內容不符，$restore"
echo "SUCCESS：已寫入 $new 並讀回比對，可以 reboot 了"
