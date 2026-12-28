# gl-mg1300-region

[English](README.md)

改 GL.iNet GL-MG1300（Mango 2）區碼的小腳本：改寫 `factory` 分割區 `0x4088` 的兩個字母，例如大陸版的 `CN` 改成 `US`。其他型號的位置不同，不能套用。

> [!WARNING]
> `factory` 分割區裡有這台機器獨有的出廠資料。寫錯或寫入時斷電，都可能弄壞它。GL.iNet 不提供改區，風險自負。

> [!IMPORTANT]
> 目前在韌體 4.11.2 實機上只跑過試跑；寫入那一段是用假檔案測的，**還沒真的寫進快閃**。

## 它會檢查什麼

- 型號是 `glinet,gl-mg1300`，`factory` 是 64 KiB 的 `mtd2`
- 韌體自己宣告的區碼位置是 `factory 0x4088`
- 快閃上讀到的區碼跟系統回報的一樣
- 寫進去的內容跟原本最多差兩個位元組

不加 `--write` 只試跑。寫入前備份到路由器的 `/root/factory-<原區碼>.bin`，寫完整區讀回比對。

## 用法

先在 `http://192.168.8.1` 設好管理密碼，再把 `factory` 備份到電腦。這個備份**不要上傳到任何地方**：

```sh
ssh root@192.168.8.1 'dd if=/dev/mtd2 bs=65536 count=1 2>/dev/null' > factory-backup.bin
```

傳腳本上去：

```sh
ssh root@192.168.8.1 'cat > /tmp/mg1300-region.sh' < mg1300-region.sh
```

在路由器上：

```sh
sh /tmp/mg1300-region.sh US           # 試跑，不寫入
sh /tmp/mg1300-region.sh US --write   # 寫入，期間不要斷電
```

看到 `SUCCESS` 才 `reboot`，重開後用 `cat /proc/gl-hw-info/country_code` 確認。開始寫入後出現 `ERROR` 不要重開機，照訊息裡的還原指令處理；寫入前的 `ERROR` 代表什麼都沒改。

區碼不會帶動 Wi-Fi 國家碼，要另外改，各國規定不同：

```sh
uci set wireless.radio0.country=US
uci set wireless.radio1.country=US
uci commit wireless
wifi reload
```

## 測試

在電腦上用假檔案測，不碰任何實機：

```sh
sh test-region.sh
```

## 參考

- 區碼位置來自 Vladimir Evgrafov 的 [A surprise CN region on my Mango 2](https://evgrafov.su/en/notes/gl-mg1300-cn-region/)
- 完整的旅行路由器安全設定：[自己帶一台旅行路由器](https://blog.2ac.io/posts/gl-mg1300-travel-router/)

## 授權

[MIT](LICENSE)
