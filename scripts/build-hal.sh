#!/usr/bin/env bash
set -eo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
cd "$1"
test -f build/envsetup.sh
test -f device/xiaomi/whyred/BoardConfig.mk
test -f kernel/xiaomi/whyred/arch/arm64/configs/whyred-perf_defconfig
export ANDROID_ROOT="$PWD" DEVICE=whyred VENDOR=xiaomi
if [ ! -d external/libhybris ]; then
    git clone --recurse-submodules https://github.com/mer-hybris/libhybris.git external/libhybris
fi
if [ ! -f .whyred-hybris-patched ]; then
    bash hybris-patches/apply-patches.sh --mb
    touch .whyred-hybris-patched
fi

board=device/xiaomi/whyred/BoardConfig.mk
sed -i 's/^TARGET_KERNEL_CONFIG := whyred_defconfig$/TARGET_KERNEL_CONFIG := whyred-perf_defconfig/' "$board"
# Required Sailfish OS kernel settings (mer-kernel-check).
# Change the source defconfig, not the generated KERNEL_OBJ/.config.
kernel=kernel/xiaomi/whyred
defconfig="$kernel/arch/arm64/configs/whyred-perf_defconfig"
config_tmp=$(mktemp)
trap 'rm -f "$config_tmp" "$config_tmp.swp"' EXIT
cp "$defconfig" "$config_tmp"
bash "$kernel/scripts/config" --file "$config_tmp" \
    --enable SYSVIPC --enable NAMESPACES --enable UTS_NS \
    --enable DEVTMPFS --enable DEVTMPFS_MOUNT --enable FHANDLE \
    --disable DUMMY --enable TTY --enable VT \
    --enable PPP --enable PPP_SYNC_TTY
if ! cmp -s "$config_tmp" "$defconfig"; then
    cp "$config_tmp" "$defconfig"
    echo "Updated whyred kernel defconfig for Sailfish OS"
fi
rm -f "$config_tmp"
trap - EXIT

# Prefer the historical 9.0.5 compiler if present, otherwise the Android 9
# bundled compiler. The default LLVM_PREBUILTS_VERSION is empty in this tree,
# so set the actual path explicitly instead of deleting the pin alone.
clang_root="$ANDROID_ROOT/prebuilts/clang/host/linux-x86"
clang_dir=
while IFS= read -r info; do
    if grep -qF '9.0.5' "$info" && [ -x "$(dirname "$info")/bin/clang" ]; then
        clang_dir="$(dirname "$info")"
        break
    fi
done < <(find "$clang_root" -name AndroidVersion.txt)
if [ -z "$clang_dir" ]; then
    clang_dir="$clang_root/clang-4691093"
    clang_version=6.0.2
else
    clang_version=9.0.5
fi
test -x "$clang_dir/bin/clang"
"$clang_dir/bin/clang" --version
sed -i -E '/^TARGET_KERNEL_CLANG_(VERSION|PATH)[[:space:]]*:?=/d' "$board"
printf '\nTARGET_KERNEL_CLANG_VERSION := %s\nTARGET_KERNEL_CLANG_PATH := %s\n' "$clang_version" "$clang_dir/bin" >> "$board"
grep -E '^TARGET_KERNEL_(CONFIG|CLANG_VERSION|CLANG_PATH)[[:space:]]*:=' "$board"

# Legacy shell helpers use nonzero statuses as ordinary control flow.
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
make -j"$(nproc)" hybris-hal droidmedia libdroidmedia libminisf minimediaservice minisfservice 2>&1 | tee whyred-hal.log
status=$?
if [ "$status" -ne 0 ]; then exit "$status"; fi
set -e
test -s out/target/product/whyred/hybris-boot.img
# Check the actual generated config after Kconfig resolves dependencies.
hybris/mer-kernel-check/mer_verify_kernel_config \
    out/target/product/whyred/obj/KERNEL_OBJ/.config 2>&1 | tee whyred-kernel-check.log
echo "Experimental HAL output; not a flashable ROM."
