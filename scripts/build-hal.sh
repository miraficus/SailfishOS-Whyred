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
# The historical device tree requests Clang 9.0.5 (from a newer Android base).
# LineageOS 16.0 resolves clang versions via AndroidVersion.txt. If that
# version is not in the checked-out prebuilts, use the Android base's default.
board=device/xiaomi/whyred/BoardConfig.mk
clang_root=prebuilts/clang/host/linux-x86
if grep -q '^TARGET_KERNEL_CLANG_VERSION := 9\.0\.5# Legacy Android shell helpers use nonzero statuses as ordinary control flow.
# In particular, breakfast's grep returns 1 for a bare device codename.
set +e
source build/envsetup.sh
if ! declare -F lunch >/dev/null; then
    echo "Android environment setup failed" >&2
    exit 1
fi
lunch lineage_whyred-userdebug > >(tee whyred-setup.log) 2>&1
status=$?
if [ "$status" -ne 0 ] || [ "$TARGET_PRODUCT" != lineage_whyred ]; then
    echo "Failed to select lineage_whyred-userdebug" >&2
    exit 1
fi
make -j"$(nproc)" hybris-hal droidmedia 2>&1 | tee whyred-hal.log
status=$?
if [ "$status" -ne 0 ]; then exit "$status"; fi
set -e
test -s out/target/product/whyred/hybris-boot.img
echo "Experimental HAL output; not a flashable ROM."
 "$board"; then
    matches="$(find "$clang_root" -name AndroidVersion.txt -exec grep -lF '9.0.5' '{}' \;)"
    if [ -z "$matches" ]; then
        if [ ! -x "$clang_root/clang-4691093/bin/clang" ]; then
            echo "Neither requested Clang 9.0.5 nor Android 9 default clang-4691093 found." >&2
            exit 1
        fi
        echo "Clang 9.0.5 not available; trying the Android 9 default Clang."
        sed -i '/^TARGET_KERNEL_CLANG_VERSION := 9\.0\.5$/d' "$board"
    fi
fi
# Legacy Android shell helpers use nonzero statuses as ordinary control flow.
# In particular, breakfast's grep returns 1 for a bare device codename.
set +e
source build/envsetup.sh
if ! declare -F lunch >/dev/null; then
    echo "Android environment setup failed" >&2
    exit 1
fi
lunch lineage_whyred-userdebug > >(tee whyred-setup.log) 2>&1
status=$?
if [ "$status" -ne 0 ] || [ "$TARGET_PRODUCT" != lineage_whyred ]; then
    echo "Failed to select lineage_whyred-userdebug" >&2
    exit 1
fi
make -j"$(nproc)" hybris-hal droidmedia 2>&1 | tee whyred-hal.log
status=$?
if [ "$status" -ne 0 ]; then exit "$status"; fi
set -e
test -s out/target/product/whyred/hybris-boot.img
echo "Experimental HAL output; not a flashable ROM."
