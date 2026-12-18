#!/usr/bin/env bash
# Stage the first-UI fixes after the Android 9 targeted builds have succeeded.
# Does not flash the phone or modify an installed Sailfish root filesystem.
set -euo pipefail
if (( $# != 2 )); then
    echo "Usage: bash $0 ANDROID_ROOT NEW_ROOTFS_OVERLAY" >&2
    exit 2
fi
product=$1/out/target/product/whyred
overlay=$2
required=(
    system/etc/selinux/plat_property_contexts
    vendor/etc/selinux/vendor_property_contexts
    system/etc/init/hwservicemanager.rc
    vendor/etc/init/vndservicemanager.rc
    system/etc/vintf/manifest.xml
    vendor/etc/vintf/manifest.xml
    system/bin/hwservicemanager
    vendor/bin/vndservicemanager
    vendor/bin/hw/android.hardware.graphics.composer@2.1-service
    vendor/bin/hw/android.hardware.graphics.allocator@2.0-service
    vendor/bin/hw/android.hardware.configstore@1.1-service
    vendor/etc/init/android.hardware.configstore@1.1-service.rc
    vendor/etc/seccomp_policy/configstore@1.1.policy
    vendor/lib64/libhwminijail.so
    system/lib64/libminijail.so
)
for f in "${required[@]}"; do
    test -s "$product/$f" || { echo "Missing build output: $product/$f" >&2; exit 1; }
done
mkdir -p "$(dirname "$overlay")"
mkdir "$overlay"
mkdir -p "$overlay/etc/systemd/system/local-fs.target.wants" "$overlay/var/lib/environment/compositor"
cp "$product/system/etc/selinux/plat_property_contexts" "$overlay/plat_property_contexts"
cp "$product/vendor/etc/selinux/vendor_property_contexts" "$overlay/vendor_property_contexts"
cat > "$overlay/etc/systemd/system/system.mount" <<'UNIT'
[Unit]
Description=Android System Partition
Before=local-fs.target droid-hal-init.service

[Mount]
What=/dev/mmcblk0p61
Where=/system
Type=ext4
Options=ro

[Install]
WantedBy=local-fs.target
UNIT
ln -s ../system.mount "$overlay/etc/systemd/system/local-fs.target.wants/system.mount"
cat > "$overlay/var/lib/environment/compositor/droid-hal-device.conf" <<'CONF'
# Config for xiaomi/whyred
EGL_PLATFORM=hwcomposer
QT_QPA_PLATFORM=hwcomposer
# Verified on the first-UI test device: synaptics_dsx is event2, event4 is the Hall sensor.
LIPSTICK_OPTIONS=-plugin evdevtouch:/dev/input/event2 -plugin evdevkeyboard:keymap=/usr/share/qt5/keymaps/droid.qmap
CONF
# Apply only to Android build outputs, not the source tree. Experimental
# development workaround; existing Sailfish libselinux_stubs.so is required.
preload='    setenv LD_PRELOAD /usr/libexec/droid-hybris/system/lib64/libselinux_stubs.so'
for service in hwservicemanager vndservicemanager; do
    case "$service" in
        hwservicemanager) rc="$product/system/etc/init/$service.rc" ;;
        vndservicemanager) rc="$product/vendor/etc/init/$service.rc" ;;
    esac
    grep -q "^service $service " "$rc" || { echo "Unexpected RC: $rc" >&2; exit 1; }
    if ! grep -Fxq "$preload" "$rc"; then
        sed -i "/^service $service /a\\$preload" "$rc"
    fi
done
echo "Rootfs overlay: $overlay"
echo "Android service RC files updated in $product."
echo "Review the overlay and rebuild/check the system and vendor images before installation."
