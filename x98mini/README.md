# X98mini (Amlogic S4 / S905W2, 4GB RAM, 32GB eMMC) — Linux 6.18.y board support

本目錄是本專案在 ophub `linux-6.18.y` 樹上做 S4（S905W2）支援的工作目錄。

## 硬體

| 項目 | 內容 |
|---|---|
| SoC | Amlogic S4 / S905W2 |
| RAM | 4GB（`memory@0` = `0xf0000000`，secmon 保留 52MiB） |
| eMMC | DF4032 29.1GiB（`mmc@fe08c000`，另有 boot0/boot1/rpmb） |
| SD | `mmc@fe08a000`，4-bit、GPIOC_0~6 |
| 網卡 | 內建 100M PHY（PHY ID `0x01803301`），只有 100baseT/Full |
| WiFi/BT | W522A（未適配，`mmc2`/`fe088000` 目前認到 `vendor=0x8888` 的假 SDIO 裝置） |

## 目前狀態（2026-11-30）

已可在實機上開機進入 Armbian（`Armbian-unofficial 26.11.0-trunk trixie`）：

- ✅ 開機、rootfs、systemd、SSH
- ✅ eth0（100Mb/s Full，PHY 補丁生效）
- ✅ SD 卡（**必須 12MHz legacy timing**，見下）
- ✅ USB 主機（xhci，可認到 USB 儲存裝置）
- ⚠️ HDMI / VPU：節點已描述，但 `hdmi_tx` 一綁定就掛死，尚未修
- ❌ WiFi/BT、CPU DVFS

### SD 時脈是關鍵（踩過很久的坑）

`max-frequency = <50000000>` + `cap-sd-highspeed` 在這張卡／這個插槽上訊號餘裕不足：
掛載可以成功，但連續讀幾 MB 就開始 `I/O error, dev mmcblk0`，
`switch_root` 進真 rootfs 之後必定 panic。

改成 **`max-frequency = <12000000>`、移除 `cap-sd-highspeed`（legacy timing）** 後完全穩定：

```
/sys/kernel/debug/mmc0/ios → clock 12000000 Hz / 4 bits / timing spec 0 (legacy)
dd if=/dev/mmcblk0 bs=1M count=300 → 5.0 MB/s, 0 error
```

也不能一路往下調：400kHz/1-bit 會撞 `meson_mmc_get_timeout_msecs()` 的 128ms
描述符上限（讀 32KB 需要 655ms），必定 `Timeout - status 0x3000`。

現用變體：`meson-s4-s905w2-x98mini-flat-usb-sd12.dts`
（USB 開、顯示關、SD 12MHz legacy、`broken-cd`）。

## 目錄

```
x98mini/
├── README.md      本文件
└── build.sh       編譯 Image + 指定 dtb（cpp+dtc，不依賴 make 的 dtb 目標）
```

板級 dts 位於 `arch/arm64/boot/dts/amlogic/`：

- `meson-s4-s905w2-x98mini.dts` — 主體（完整節點）
- `-flat-usb-sd12.dts` — **現用**：USB 開、HDMI/VPU 關、SD 12MHz legacy
- `-flat-usb-sd6.dts` — 同上但 6MHz（備援）
- `-flat-usb-sd25hs.dts` — 25MHz 保留 highspeed
- `-flat-usb.dts` — 50MHz（會 I/O error，留作對照）
- 其餘 `-nodisp / -vpuonly / -hdmionly / -bothoff / -full-nousb / -flat-nousb*` 為除錯過程的中間變體

## 編譯

```
./x98mini/build.sh            # Image + 全部 x98mini dtb
./x98mini/build.sh sd12       # 只編 flat-usb-sd12.dtb
```

產物：`arch/arm64/boot/Image`、`arch/arm64/boot/dts/amlogic/*.dtb`

## 部署（TF 卡 FAT 分區）

`uEnv.txt`：

```
LINUX=/zImage
INITRD=/uInitrd
FDT=/dtb/amlogic/meson-s4-s905w2-x98mini-flat-usb-sd12.dtb
APPEND=root=UUID=3441fbf9-f735-4903-acc3-43e4eb8fc4c3 rootfstype=ext4 rootwait rw \
       console=tty0 no_console_suspend pd_ignore_unused clk_ignore_unused \
       net.ifnames=0 ignore_loglevel loglevel=7 \
       ip=192.168.8.222::192.168.8.1:255.255.255.0::eth0:off panic=10
```

`zImage` = 未壓縮的 `Image` 直接改名（Amlogic 的 `booti` 吃 raw Image）。
`uInitrd` 必須是 `mkimage -A arm64 -O linux -T ramdisk -C none` 包過的 uImage，裸 gzip cpio 會被拒。

## 已知注意事項

- `/lib/modules` 若與執行中核心版本字串不同（例：樹上編出 `6.18.64+`，鏡像內是 `6.18.64-ophub`），
  `modprobe` 會全部失敗。本專案的關鍵驅動（mmc / ethernet / phy / usb / xhci）都是內建，不受影響；
  要載入外部模組時請以本樹編出模組並對齊 `CONFIG_LOCALVERSION`。
- 本機 u-boot **不支援從 USB 開機**，且同時插 U 碟 + SD 會讓開機失敗；開機來源只能是 SD 卡。
- 診斷開關（不必重編）：cmdline 加 `meson_gx_mmc.dyndbg=+p`，
  即可看到 `Timeout - status 0x2800`（RESP_TIMEOUT|END_OF_CHAIN，卡沒回話）
  與 `0x3000`（DESC_TIMEOUT|END_OF_CHAIN）。
