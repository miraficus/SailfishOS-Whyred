#!/bin/sh
# Run as root on the booted Sailfish device. No service restart or partition writes.
set -eu
umask 077
base=/tmp/whyred-config-export
mkdir -p "$base"
stage=$(mktemp -d "$base/stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT HUP INT TERM
mkdir -p "$stage/files" "$stage/state"
for path in \
    /var/lib/environment/compositor/droid-hal-device.conf \
    /etc/systemd/system/system.mount \
    /etc/pulse/default_sailfish.pa.d/droid.pa \
    /root/droid.pa.disabled \
    /plat_property_contexts /vendor_property_contexts \
    /system/etc/init/hwservicemanager.rc \
    /vendor/etc/init/vndservicemanager.rc \
    /system/etc/vintf/manifest.xml /vendor/etc/vintf/manifest.xml \
    /vendor/etc/init/android.hardware.configstore@1.1-service.rc \
    /vendor/etc/seccomp_policy/configstore@1.1.policy
do
    if [ -f "$path" ]; then
        mkdir -p "$stage/files$(dirname "$path")"
        cp "$path" "$stage/files$path"
        printf '%s\n' "$path" >> "$stage/state/present.txt"
    else
        printf '%s\n' "$path" >> "$stage/state/missing.txt"
    fi
done
uname -a > "$stage/state/uname.txt"
cat /proc/cgroups > "$stage/state/cgroups.txt"
cat /proc/swaps > "$stage/state/swaps.txt"
cat /proc/asound/cards > "$stage/state/asound-cards.txt" 2>/dev/null || :
for p in /sys/bus/msm_subsys/devices/*; do
    [ -r "$p/name" ] || continue
    printf '%s: ' "$(cat "$p/name")"
    cat "$p/state" 2>/dev/null || :
done > "$stage/state/subsystems.txt"
getprop 2>/dev/null | grep -E '^\[init\.svc\.' > "$stage/state/android-services.txt" || :
cat /proc/bus/input/devices > "$stage/state/input-devices.txt"
if [ -r /proc/config.gz ]; then
    cat /proc/config.gz > "$stage/state/running-config.gz"
fi
systemctl cat system.mount vendor.mount > "$stage/state/android-mount-units.txt" 2>&1 || :
systemctl --failed --no-pager > "$stage/state/failed-units.txt" 2>&1 || :
systemctl is-system-running > "$stage/state/system-state.txt" 2>&1 || :
tar -czf "$stage/whyred-live-config.tar.gz" -C "$stage" files state
mv "$stage/whyred-live-config.tar.gz" "$base/whyred-live-config.tar.gz"
echo "Saved $base/whyred-live-config.tar.gz"
