#!/bin/sh
# Change the GL-MG1300 region code: two letters at offset 0x4088 of the factory
# partition. Run as root on the router.
#   sh mg1300-region.sh US           dry run, writes nothing
#   sh mg1300-region.sh US --write   back up, write, then read back and compare
set -eu
export LC_ALL=C   # otherwise some shells let [A-Z] match lowercase

die() { echo "ERROR: $*" >&2; exit 1; }
new=${1:-}
case $new in [A-Z][A-Z]) ;; *) die "usage: sh mg1300-region.sh US [--write]" ;; esac

# Stop unless model, partition and the offset declared by the firmware all match
[ "$(cat /tmp/sysinfo/board_name)" = glinet,gl-mg1300 ] || die "this is not a GL-MG1300"
grep -q '^mtd2: 00010000 00010000 "factory"$' /proc/mtd || die "the factory partition is not what this script expects"
pos=$(tr '\000' ' ' < /sys/firmware/devicetree/base/gl_hw/factory_data/country_code)
[ "$pos" = "factory 0x4088 " ] || die "the firmware does not declare the country code at 0x4088"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dd if=/dev/mtd2 of="$tmp/old" bs=65536 2>/dev/null
[ "$(wc -c < "$tmp/old")" -eq 65536 ] || die "incomplete read of the factory partition"

# 0x4088 = 16520. It must match what the system reports, which confirms the offset
old=$(dd if="$tmp/old" bs=1 skip=16520 count=2 2>/dev/null)
[ "$old" = "$(cat /proc/gl-hw-info/country_code)" ] || die "flash and system disagree on the country code (changed but not rebooted?)"
[ "$old" != "$new" ] || { echo "already $new, nothing to do"; exit 0; }

# New image = head + new code + tail; at most two bytes may differ from the old one
{ head -c 16520 "$tmp/old"; printf %s "$new"; tail -c +16523 "$tmp/old"; } > "$tmp/new"
[ "$(wc -c < "$tmp/new")" -eq 65536 ] || die "the new image has the wrong size"
[ "$(cmp -l "$tmp/old" "$tmp/new" | wc -l)" -le 2 ] || die "something outside the country code changed"
echo "0x4088: $old -> $new"
[ "${2:-}" = --write ] || { echo "Dry run only, nothing written. Add --write to apply."; exit 0; }

bak=/root/factory-$old.bin
[ -e "$bak" ] || cp "$tmp/old" "$bak"
cmp -s "$tmp/old" "$bak" || die "$bak already exists with different content, move it away first"
sync

restore="DO NOT REBOOT. Restore with: mtd write $bak factory"
mtd write "$tmp/new" factory || die "write failed. $restore"
dd if=/dev/mtd2 of="$tmp/check" bs=65536 2>/dev/null
cmp -s "$tmp/new" "$tmp/check" || die "read-back mismatch. $restore"
echo "SUCCESS: wrote $new and verified it by reading back. You can reboot now."
