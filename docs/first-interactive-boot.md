# First interactive boot — 2026-12-18

Sailfish OS 5.1.0.11 (aarch64) reached the setup wizard on Whyred, and touch worked after selecting the Synaptics device. Homescreen completion and other hardware are still to be tested. The Android userspace is LineageOS 16.0 / Android 9, not Android 11.

## Preserve the working state before further experiments

On the Linux host, select the exact temporary Hybris boot image that last booted successfully. The kernel reports `4.4.302-lineageos-gdede01ba9b65` in the first graphical boot. Do not substitute an older bootloop image. The following example assumes the build output still contains that kernel:

```bash
REPO="$HOME/GITHUB/SailfishOS-Whyred"
BACKUP="$HOME/whyred-backups/first-ui-$(date +%Y%m%d-%H%M%S)"
# Replace the boot image path with the actual successful image if necessary.
bash "$REPO/scripts/backup-working-kernel.sh" \
    "$HOME/whyred-kernel-lineage18" \
    "$HOME/whyred-kernel-lineage18-out" \
    "$HOME/whyred-bootlogs/test-lineage18-vt-fixed.img" \
    "$BACKUP"
```

This saves the local config, kernel binary, selected boot image, committed source diff from 2e69f2ae550d, tracked uncommitted changes, Git metadata and checksums outside the Git repository. It checks whether the selected boot image contains the copied kernel. A mismatch means the build output is not necessarily the running kernel; retain both artifacts and locate the matching build. Untracked source files are listed, not copied. The exact live config is the definitive reference.

Transfer the read-only backup helper to the phone while it runs, using a local USB HTTP server. On the host, in another terminal:

```bash
cd "$HOME/GITHUB/SailfishOS-Whyred/scripts"
python3 -m http.server 8765 --bind 192.168.2.1
```

Use the existing USB link and telnet session (port 2323). On the **phone** as root:

```sh
/bin/busybox-static wget -O /tmp/backup-live-config.sh \
    http://192.168.2.1:8765/backup-live-config.sh
sh /tmp/backup-live-config.sh
/bin/busybox-static httpd -f -p 192.168.2.15:8766 -h /tmp/whyred-config-export
```

If the phone Buildroot/BusyBox does not have the httpd applet, use another existing local transfer mechanism; the archive stays in /tmp until a reboot. In the host terminal where BACKUP was set:

```bash
curl -f http://192.168.2.15:8766/whyred-live-config.tar.gz \
    -o "$BACKUP/whyred-live-config.tar.gz"
tar -tzf "$BACKUP/whyred-live-config.tar.gz"
(cd "$BACKUP" && sha256sum whyred-live-config.tar.gz > live-config.sha256)
```

Stop both HTTP servers after the transfer. No reboot is necessary. The archive intentionally contains a whitelist of adaptation configuration files and minimal diagnostic state, not personal data, full partitions or proprietary libraries. Keep the backups local; review any files before publishing. If present, compare the live compressed config with the local build:

```bash
tar -xOf "$BACKUP/whyred-live-config.tar.gz" state/running-config.gz | gzip -dc > "$BACKUP/running.config"
diff -u "$BACKUP/kernel.config" "$BACKUP/running.config"
```

## Kernel changes

- Source: LineageOS 18.1 Xiaomi SDM660, base `2e69f2ae550d`; local branch `sailfish-vt-fix`.
- Clang 10 for arm64, Android 4.9 cross-binutils, GCC 9 for ARM32 vDSO. Commit `be6352bb2b7` corrects the vDSO compiler flag check (cc32-option).
- Start with whyred_defconfig; incrementally enable DEVTMPFS, DEVTMPFS_MOUNT, SYSVIPC, FHANDLE, MEMCG, then VT/VT_CONSOLE with the TTY patch. Use olddefconfig after editing .config and retain the actual verified config rather than assuming this list is exhaustive.
- Revert Qualcomm TTY changes 39211e0b21d, 8c5bbe67b5e and 642b725c9cc. The final revert conflicts in tty_buffer.c: remove the obsolete guarded kthread_stop calls together with the removed worker_thread field. The serial driver's independent kthreads must remain intact.
- The initial broad config bootlooped; the patched VT kernel boots with tty7, devtmpfs, memory cgroups and a running defaultuser session. Test Bluetooth after the TTY reverts.

## Android 9 changes

The minimal system/vendor builds originally lacked components needed by the Hybris HAL. In Ubuntu HABUILD SDK, use the existing Android build environment. The missing system/hwservicemanager project was added as a local manifest project from AOSP, revision refs/tags/android-9.0.0_r46 (same source baseline as system/libhidl). If it is absent from the resolved manifest, add the following local manifest entry and sync that project:

```xml
<manifest>
  <project path="system/hwservicemanager" name="platform/system/hwservicemanager"
           remote="aosp" revision="refs/tags/android-9.0.0_r46" groups="pdk"/>
</manifest>
```

The following targeted module names record the successful bring-up work (run in stages if needed rather than forcing a full Android build):

```bash
make -j12 plat_property_contexts vendor_property_contexts
make -j12 hwservicemanager vndservicemanager logd
make -j12 android.hardware.graphics.allocator@2.0-impl android.hardware.graphics.allocator@2.0-service \
    android.hardware.graphics.composer@2.1-impl android.hardware.graphics.composer@2.1-service \
    android.hardware.graphics.mapper@2.0-impl gralloc.sdm660 hwcomposer.sdm660
make -j12 device_manifest.xml framework_manifest.xml
make -j12 android.hardware.configstore@1.1-service configstore@1.1.policy libhwminijail libminijail
```

Keep Android 9 build.prop and the existing working vendor layout. Full Android builds hit unrelated d8/recovery dependencies; targeted builds plus systemimage-nodeps/vendorimage-nodeps were used to generate minimal images. These are not complete Android ROMs.

The experimental staging helper makes a separate Sailfish rootfs overlay (root-level property contexts, read-only system mount and corrected compositor config) and patches the two Android service-manager init RC files in the local build output. It does not install anything on the phone:

```bash
bash "$HOME/GITHUB/SailfishOS-Whyred/scripts/stage-first-ui-fixes.sh" \
    "$HOME/whyred-hadk" "$HOME/whyred-first-ui-overlay"
```

The existing vendor.mount and libselinux_stubs.so from the working adaptation are also required. The preload workaround is strictly for this development build; it is not a validated security configuration. Rebuilding the modules may overwrite the output RC edits. Review staged files and include them in the matching RPM/rootfs and minimal Android images; the helper is not a complete packaging solution.

ConfigStore needs the following generated outputs in addition to the already installed VINTF manifests and graphics HALs:

- vendor/bin/hw/android.hardware.configstore@1.1-service
- vendor/etc/init/android.hardware.configstore@1.1-service.rc
- vendor/etc/seccomp_policy/configstore@1.1.policy
- vendor/lib64/libhwminijail.so
- system/lib64/libminijail.so

The missing VINTF entries previously prevented libhybris from locating the composer even when its process was running. Once the manifests were installed, graphics libraries loaded. ConfigStore then resolved the remaining wizard startup wait.

## Touch input

The Synaptics touchscreen reported raw multitouch coordinates from /dev/input/event2. /dev/input/event4 belonged to the Hall sensor. Switching the evdevtouch option in /var/lib/environment/compositor/droid-hal-device.conf to event2 restored touch on the test hardware.

Event numbers may change across kernel versions or device variants. Verify with /proc/bus/input/devices; a stable device path is a future improvement. Do not assume the same event number on every Whyred.

## Outstanding

Complete the wizard and verify Lipstick, suspend/resume, Wi-Fi, Bluetooth, audio, modem, GNSS, camera, sensors and power management. Resolve remaining missing Android libraries and DPM dependencies. Integrate exact kernel config/patches and HAL changes into the RPM and installer build; repair recovery extraction. Keep debug access and temporary fastboot boot available. No public ROM is ready.
