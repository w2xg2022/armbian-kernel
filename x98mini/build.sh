#!/bin/bash
# X98mini (Amlogic S4 / S905W2) kernel + dtb build helper
#
#   ./x98mini/build.sh          # 編 Image 與全部 x98mini dtb
#   ./x98mini/build.sh sd12     # 只編 flat-usb-sd12.dtb
#
set -e

R=$(cd "$(dirname "$0")/.." && pwd)
ARCH=arm64
CROSS=${CROSS_COMPILE:-aarch64-linux-gnu-}
DTS=$R/arch/arm64/boot/dts/amlogic
DEFCONFIG=${DEFCONFIG:-x98mini_defconfig}
JOBS=${JOBS:-$(nproc)}

VARIANT="$1"
if [ -n "$VARIANT" ]; then
    NAMES="$VARIANT"
else
    NAMES="flat-usb-sd12 flat-usb-sd6 flat-usb-sd25hs flat-usb"
fi

cd "$R"

if [ ! -f .config ]; then
    echo "==> $DEFCONFIG"
    make ARCH=$ARCH CROSS_COMPILE=$CROSS "$DEFCONFIG"
fi

echo "==> Image (jobs=$JOBS)"
make ARCH=$ARCH CROSS_COMPILE=$CROSS -j"$JOBS" Image

for n in $NAMES; do
    src="$DTS/meson-s4-s905w2-x98mini-$n.dts"
    [ -f "$src" ] || { echo "skip: $src not found"; continue; }
    echo "==> dtb meson-s4-s905w2-x98mini-$n"
    cpp -nostdinc \
        -I "$R/include" \
        -I "$R/arch/arm64/boot/dts" \
        -undef -D__DTS__ -x assembler-with-cpp \
        "$src" -o "/tmp/x98mini-$n.pp"
    dtc -I dts -O dtb -o "$DTS/meson-s4-s905w2-x98mini-$n.dtb" "/tmp/x98mini-$n.pp"
    ls -l "$DTS/meson-s4-s905w2-x98mini-$n.dtb"
done

echo
echo "Image : $R/arch/arm64/boot/Image"
echo "dtb   : $DTS/meson-s4-s905w2-x98mini-*.dtb"
