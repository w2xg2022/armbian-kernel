# X98mini (S905W2 / S4) Armbian 核心配方

分支：`x98mini/cloud-6.18.66`（基底：ophub linux-6.18.y）

## 內容
- `arch/arm64/configs/x98mini_defconfig` — 與實機 `/boot/config-6.18.66-ophub` 相同，另加
  `CONFIG_ARM_MESON_S4_CPUFREQ=y`（內建，不用再另外塞 .ko）、`CONFIG_NETCONSOLE=y`。
- `arch/arm64/boot/dts/amlogic/meson-s4-s905w2-x98mini.dts` — 含
  - `amlogic,s4-cpufreq` + `opp-table-cpu`（11 檔 100MHz–1.8GHz）
  - `soc-thermal`（85C 降頻）
  - `vdd_gpu`（regulator-fixed）+ `&mali { mali-supply = <&vdd_gpu>; }`，解決
    `panfrost: _opp_set_regulators: no regulator (mali) found`
- `drivers/cpufreq/meson-s4-cpufreq.c` — S4 CPU 調頻驅動（內建）。

## HDMI 現況（刻意保留原廠行為）
本分支**不動 HDMI 中斷策略**，維持 ophub 的 `disable_irq(irq)`：

- 優點：開機穩定，不會出現 PHY 中斷執行緒與 HDMI PLL 設定互鎖。
- 代價：開機時 EDID 讀不到（`edid=0`），解析度靠 `uEnv.txt` 指定。

因此 `uEnv.txt` 的 `APPEND` 必須含：

```
video=HDMI-A-1:1920x1080@60
```

## 已驗證的死路（不要再試）
- 執行期改解析度（`modetest -s 35@43:1920x1080`）→ 整個 kernel 鎖死。
- 開機就開中斷並遮 PHY/HPD → 連 `connected` 都判斷不出來，`edid=0`。
- DDC 改輪詢（在 probe 之後設 `ddc_poll`）→ 黑屏 + 無網路。
- `fbset -g`、`echo on/off > .../force` 皆無效。

## 產物
Actions 產出 `x98mini-kernel-<VER>.tar.gz`，內含：
- `boot/zImage`（= Image，直接覆蓋 `/boot/zImage`）
- `boot/dtb/amlogic/meson-s4-s905w2-x98mini.dtb`
- `config-*`、`System.map-*`、`MD5SUMS`
