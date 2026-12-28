# gl-mg1300-region

[正體中文版](README.zh-TW.md)

A small script that changes the region code on a GL.iNet GL-MG1300 (Mango 2). It rewrites the two letters at offset `0x4088` of the `factory` partition, for example from `CN` (mainland China version) to `US`. Other models use different offsets, so do not run it on them.

> [!WARNING]
> The `factory` partition holds data unique to your unit. A wrong write, or losing power during the write, can damage it. GL.iNet does not support changing the region. Use at your own risk.

> [!IMPORTANT]
> On real hardware (firmware 4.11.2) only the dry run has been run. The write path has been tested against fake files only and **has never written to real flash**.

## What it checks

- The board is `glinet,gl-mg1300` and `factory` is a 64 KiB `mtd2`
- The firmware itself declares the country code at `factory 0x4088`
- The code read from flash matches what the system reports
- The new image differs from the original by no more than two bytes

Without `--write` it only does a dry run. Before writing, it saves a backup to `/root/factory-<old code>.bin` on the router. After writing, it reads the whole partition back and compares.

## Usage

Set an admin password at `http://192.168.8.1` first, then back up `factory` to your computer. **Never upload this backup anywhere**:

```sh
ssh root@192.168.8.1 'dd if=/dev/mtd2 bs=65536 count=1 2>/dev/null' > factory-backup.bin
```

Copy the script to the router:

```sh
ssh root@192.168.8.1 'cat > /tmp/mg1300-region.sh' < mg1300-region.sh
```

On the router:

```sh
sh /tmp/mg1300-region.sh US           # dry run, writes nothing
sh /tmp/mg1300-region.sh US --write   # write; keep the power connected
```

The script's messages are in Traditional Chinese. `reboot` only after you see `SUCCESS`, then check with `cat /proc/gl-hw-info/country_code`. If `ERROR` appears after writing has started, do not reboot; run the restore command shown in the message. An `ERROR` before that means nothing was changed.

Changing the region does not change the Wi-Fi country code. Set it separately, to a value that is legal where you use the router:

```sh
uci set wireless.radio0.country=US
uci set wireless.radio1.country=US
uci commit wireless
wifi reload
```

## Tests

Runs on your computer against fake files and touches no device:

```sh
sh test-region.sh
```

## Credits

- The offset was found by Vladimir Evgrafov: [A surprise CN region on my Mango 2](https://evgrafov.su/en/notes/gl-mg1300-cn-region/)
- Full travel router hardening guide (Traditional Chinese): [自己帶一台旅行路由器](https://blog.2ac.io/posts/gl-mg1300-travel-router/)

## License

[MIT](LICENSE)
