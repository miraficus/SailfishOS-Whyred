#!/usr/bin/env bash
set -eo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
cd "$1"
test -f build/envsetup.sh
test -f device/xiaomi/whyred/BoardConfig.mk
test -f kernel/xiaomi/whyred/arch/arm64/configs/whyred-perf_defconfig
export ANDROID_ROOT="$PWD" DEVICE=whyred VENDOR=xiaomi
# Android 9 requires the Android-side libhybris source and patch set.
if [ ! -d external/libhybris ]; then
    git clone --recurse-submodules https://github.com/mer-hybris/libhybris.git external/libhybris
fi
if [ ! -f .whyred-hybris-patched ]; then
    bash hybris-patches/apply-patches.sh --mb
    touch .whyred-hybris-patched
fi
# Correct a mismatch between the historical device tree and kernel.
sed -i 's/^TARGET_KERNEL_CONFIG := whyred_defconfig$/TARGET_KERNEL_CONFIG := whyred-perf_defconfig/' device/xiaomi/whyred/BoardConfig.mk
grep -E '^TARGET_KERNEL_CONFIG[[:space:]]*:=' device/xiaomi/whyred/BoardConfig.mk
source build/envsetup.sh
breakfast whyred
make -j"$(nproc)" hybris-hal droidmedia 2>&1 | tee whyred-hal.log
test -s out/target/product/whyred/hybris-boot.img
echo "Experimental HAL output; not a flashable ROM."
