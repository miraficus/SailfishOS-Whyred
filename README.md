# Sailfish OS for Xiaomi Redmi Note 5 / Pro (whyred)

Experimental revival of the community adaptation, targeting **Sailfish OS 5.1.0.11 (Pispala), aarch64**.

**Development status (2026-12-18, end of session):** Sailfish OS 5.1.0.11 reaches the homescreen on physical Whyred hardware. Touch, app launching and vibration are confirmed. The experimental LineageOS 18.1-based kernel with Android 9 userspace can initialize ADSP and register audio hardware, but audible playback and camera capture are not yet confirmed. The permanent boot partition still needs validation. This is a local development build, not a daily driver or public release. See the [end-of-session checkpoint](docs/session-checkpoint-2026-12-18.md).

## Baseline

- Android 9 / LineageOS 16.0, ARM64
- Official [mer-hybris Android manifest](https://github.com/mer-hybris/android/tree/hybris-16.0)
- Device-specific sources from [SailfishOS-Whyred-sdm660](https://github.com/SailfishOS-Whyred-sdm660)
- [HADK documentation](https://hadk.sailfishos.org/) and [Android 9 porting notes](https://github.com/mer-hybris/hadk-faq#33-hybris-160)

The historical manifest registers hybris-boot twice. The device BoardConfig requests whyred_defconfig, but the selected kernel contains whyred-perf_defconfig. The old CI is for Vince. This repository starts from the official Android base with a separate local manifest, explicitly replaces hybris-boot and adds the device settings dependency.

## First milestone: Android HAL

Run the source check from any Linux machine with git and Python 3:
```bash
bash scripts/check-sources.sh
```

Set up the Android 9 HABUILD SDK according to HADK (an appropriate legacy Ubuntu build environment). Use a 64-bit x86 Linux host, preferably at least 16 GB RAM and 150 GB free disk. Install repo and configure your Git name/email there. Then, inside the SDK:
```bash
bash /path/to/SailfishOS-Whyred/scripts/sync.sh ~/whyred-hadk
bash /path/to/SailfishOS-Whyred/scripts/build-hal.sh ~/whyred-hadk
```

The first script downloads the source tree; the second prepares Hybris patches and attempts the HAL build. No phone connection is needed. Build results and logs remain local. Branch refs are not yet pinned to a fully validated set of commits; sync records a resolved manifest. Old upstream dependencies may need additional repairs.

The GitHub Actions workflow currently checks source references and script syntax, not the full Android build.

## Second milestone: adaptation RPMs

The HAL and kernel configuration checks succeeded using Ubuntu 20.04 HABUILD SDK, and ten aarch64 droid-hal packages were built with Sailfish Platform SDK 5.1.0.11. The historical droid-hal-device submodule requires updating to the pinned revision in the preparation script. The preparation script also generates the Android 9 AID header using Python 2 and applies device-specific RPM file-list fixes.

After building HAL, still inside Ubuntu HABUILD SDK:
```bash
bash /path/to/SailfishOS-Whyred/scripts/prepare-rpms.sh ~/whyred-hadk
```

Return to Sailfish Platform SDK with the aarch64 target named xiaomi-whyred-aarch64:
```bash
source ~/.hadk.env
cd "$ANDROID_ROOT"
rpm/dhd/helpers/build_packages.sh --droid-hal
bash /path/to/SailfishOS-Whyred/scripts/prepare-configs.sh "$ANDROID_ROOT"
rpm/dhd/helpers/build_packages.sh --configs
```

The HAL and device configuration packaging stages have succeeded on the developer's machine. The configuration preparation script pins droid-hal-configs to 41cd1d9, the known working revision for this build; the scripted setup itself is not yet tested on a fresh checkout. The preparation script has been checked for syntax and repeatable patch application, not for a complete fresh build.

## Development progress

Last updated: 2026-12-18.

| Milestone | Status |
| --- | --- |
| Android 9 HAL and Hybris boot images | Built |
| Sailfish ARM64 SDK and cross-compilation | Verified |
| Droid HAL and device configuration RPMs | Built |
| Middleware and adaptation version RPMs | Built |
| Sailfish OS 5.1.0.11 rootfs and recovery ZIP | Built (alpha1 and alpha2; local test artifacts) |
| Android 9 vendor partition | Installed and verified on Whyred |
| Sailfish rootfs installation | Verified via manual extraction in recovery |
| Hybris debug shell over USB networking | Reached on actual hardware with an alternative kernel |
| Sailfish-compatible kernel that boots | Verified with patched LineageOS 18.1 kernel (4.4.302) |
| systemd and defaultuser session | Running; manual zram activation resolves reclaim wait |
| Android service managers and HIDL graphics HAL | Running; partial HAL bring-up |
| Display, first-boot wizard and Lipstick homescreen | **Working on actual hardware** |
| Touch input | **Working on the test device (Synaptics touchscreen, event2)** |
| Sailjail / app launching | Working after enabling CONFIG_PID_NS |
| Vibration | Working |
| ADSP and ALSA | Manual ADSP boot registers sdm660-snd-card |
| Audio playback and microphone | HAL/PulseAudio card available; audible playback and recording not confirmed |
| Camera | App launches with test pattern; provider still missing dependencies |
| Widevine DRM | HAL process running; playback not tested |
| Wi-Fi | Cannot enable yet |
| GNSS | HAL restarting |
| Modem, Bluetooth, sensors, suspend/resume | Not verified |

### RPMs and root filesystem

- Built libhybris, Qt HWComposer adaptation, MCE plugin, DroidMedia and droid PulseAudio middleware (including HIDL support), followed by droid-hal-version.
- Migrated the legacy YAML package patterns to the newer RPM-based device configuration and adaptation patterns.
- Fixed build-time dependency and RPM ownership conflicts (including `/etc/ofono/binder.conf`).
- Created and tested the ZIP integrity of the alpha1 and alpha2 recovery packages.
- Generated an Android 9 vendor image with the vendor build properties and firmware mount point directories. Alpha2 adds an enabled, read-only `vendor.mount` for Whyred's vendor partition.
- Some successful build fixes were applied locally and still need to be consolidated into reproducible repository scripts.

### Recovery installation findings

TWRP 3.7.0_9-0 for Whyred successfully installed the sparse vendor image. The experimental Sailfish ZIP, however, failed with recovery Error 7. The actual error in the recovery log was:

```text
tar: exec bunzip2: No such file or directory
tar: read error
```

The installer also reported that userdata was already mounted. Recovery's BusyBox contains the `bunzip2` applet, but the standalone command expected by tar is missing. As a diagnostic workaround, the archive was decompressed on the Linux host and streamed through ADB into `/data/.stowaways/sailfishos`, preserving numeric ownership. The installed rootfs was verified via `/etc/os-release` and was approximately 1.4 GiB. The generated ZIP installer still needs a permanent fix (including correct handling of already-mounted userdata).

### Kernel and boot investigation

The original Android/HAL baseline remains Android 9 (hybris-16.0). The LineageOS 18.1 kernel is being tested separately; this does **not** change the Android userspace baseline to Android 11.

| Kernel | Ramdisk | Result on actual Whyred |
| --- | --- | --- |
| Original adaptation kernel (4.4.153) | Hybris | Bootloop |
| Original adaptation kernel (4.4.153) | TWRP | Bootloop |
| Known-working TWRP kernel (4.4.179) | Hybris debug | Rootfs reached; USB debug shell on port 2323 |
| LineageOS 18.1 (4.4.302), stock Whyred defconfig | TWRP | Boots; kernel version confirmed via ADB |
| LineageOS 18.1 (4.4.302), stock Whyred defconfig | Hybris debug | USB gadget enumerates; debug shell not yet re-confirmed for this combination |
| LineageOS 18.1 (4.4.302), initial Sailfish-modified config | TWRP / Hybris | Bootloop |
| LineageOS 18.1 (4.4.302), incremental config + VT/TTY fix | Hybris debug | Boots, systemd user session runs, setup wizard renders after HAL fixes |

The TWRP-kernel experiment successfully performed the root filesystem switch and exposed a Mer Boat Loader shell. A systemd process was visible as PID 1, but systemd was offline and services were not running. The kernel lacked important features including devtmpfs, SYSVIPC, FHANDLE and VT, so this is not a successful full OS boot.

The experimental [LineageOS 18.1 kernel](https://github.com/LineageOS/android_kernel_xiaomi_sdm660/tree/lineage-18.1) (tested source revision `2e69f2ae550d`) builds with Clang 10, the Android aarch64 cross-binutils and GCC 9 for the ARM32 vDSO. A local vDSO Makefile correction makes the 32-bit compiler check its own support for `-Qunused-arguments`. The unmodified Whyred defconfig is a tested bootable baseline with that toolchain.

The initial Sailfish-modified config passed the mandatory mer-kernel-check requirements but failed to boot even with the known-working TWRP ramdisk. Its main differences from the stock baseline were:

- Enable `DEVTMPFS` and `DEVTMPFS_MOUNT`, `FHANDLE`, `SYSVIPC` and associated IPC options.
- Enable `VT` and the virtual console dependencies.
- Enable `PPP_SYNC_TTY`.
- Disable `DUMMY`.
- Enable `SECURITY_SELINUX_BOOTPARAM` with default value 0 (experimental legacy Hybris boot configuration).

Incremental testing isolated the boot regression to enabling VT with the Qualcomm TTY worker implementation. Starting from the stock Whyred defconfig, devtmpfs, SYSVIPC, FHANDLE and MEMCG were enabled and tested. VT and VT_CONSOLE then worked after reverting the following upstream changes on a local experimental kernel branch:

- `39211e0b21d` — msm_serial_hs: make the Bluetooth tty thread RT
- `8c5bbe67b5e` — tty: add tty_port_set_policy function
- `642b725c9cc` — tty: move tty_port workqueue to be a kthread (manual conflict resolution required)

The working test kernel reports `4.4.302-lineageos-gdede01ba9b65`. The user manager for UID 100000 starts successfully and a login session on tty7 is present. The kernel patches and final defconfig still need to be integrated into the repository's build process; effects on Bluetooth and other hardware have not been tested.

An unchanged fastboot splash is not proof that the phone is still in fastboot: the Hybris USB/RNDIS debug gadget can enumerate as `18d1:d001` while the display retains that splash. Checking USB networking and the debug shell is more informative than relying solely on the screen. Kernel swap experiments use temporary `fastboot boot` images to keep the installed recovery available.

## First graphical boot — 2026-12-18

The first-boot Sailfish setup wizard is now visible on actual Redmi Note 5 hardware. This was achieved with the experimental kernel above and the existing Android 9 adaptation, without migrating the Android userspace to 11.

### Android userspace and HIDL bring-up

The original Android system partition was empty and the minimal vendor image lacked important HAL components. The following manual fixes were applied during testing:

- Built the missing Android platform and vendor property contexts, allowing droid-hal-init to initialize the Android property service.
- Added the missing AOSP `system/hwservicemanager` project, aligned with the Android 9 source tag, and built the hardware and vendor service managers plus logd.
- Built targeted graphics allocator, mapper, composer, gralloc and HWComposer modules. Generated minimal system and vendor images via the nodeps image targets; enabled a read-only system mount alongside the vendor mount.
- Resolved service-manager SELinux initialization aborts by using the adaptation's existing `libselinux_stubs.so` preload for hwservicemanager and vndservicemanager. This is a local development workaround, not a validated production security configuration.
- Built `device_manifest.xml` and `framework_manifest.xml` and installed their generated manifests into `/vendor/etc/vintf/manifest.xml` and `/system/etc/vintf/manifest.xml`. This resolved HIDL transport lookup errors for graphics services.
- Confirmed registration of the composer 2.1 and allocator 2.0 services, loading of Qualcomm Adreno EGL and GLES libraries, and detection of the primary 1080 × 2160 display.
- Traced the stalled startup wizard to its wait for `android.hardware.configstore@1.0::ISurfaceFlingerConfigs/default`. Built and installed `android.hardware.configstore@1.1-service`, its init RC and seccomp policy, `libhwminijail.so` and `libminijail.so`. ConfigStore now runs and responds to queries through the 1.0 interface. After this fix the first-boot wizard appeared on the phone.

### Touchscreen — working

The live input listing identified `synaptics_dsx` as `/dev/input/event2`, while the Qt evdevtouch option incorrectly selected `/dev/input/event4` (the Hall sensor). Raw multitouch events were confirmed on event2. Correcting `LIPSTICK_OPTIONS` in `/var/lib/environment/compositor/droid-hal-device.conf` restored touch in the setup wizard. Defaultuser already belongs to the input group. A stable device path is still desirable for other kernel builds or panel variants.

### Preserve and reproduce the first interactive boot

See [first interactive boot notes](docs/first-interactive-boot.md) for targeted HAL builds, kernel changes, the local backup procedure and the experimental staging helper. The helper records the property contexts, read-only system mount, service-manager RC workarounds and corrected touchscreen configuration. The actual live kernel configuration and boot image must still be backed up on the developer's host.

### Remaining limitations

- The homescreen and native app launching have been confirmed; full GPU and power-management validation is still outstanding.
- Several non-graphics Android services still report missing shared libraries or dependencies, including Bluetooth, DRM, GNSS, multimedia and Qualcomm DPM.
- The system was started via temporary debug boot images, including a later PID_NS-enabled test kernel. A persistent normal boot image, reproducible installation and matching RPM/ZIP packaging are still outstanding.
- The live system/vendor fixes are documented and partly automated by an experimental staging helper, but are not yet integrated into the full RPM/ZIP packaging workflow. No public ROM is available.

## End-of-session checkpoint — 2026-12-18

The first-boot wizard was completed and the homescreen reached. The later kernel with `CONFIG_PID_NS=y` resolved Firejail clone errors, allowing native apps to launch. Manually enabling zram resolved the remaining systemd reclaim-memory wait. Manually starting ADSP registered the ALSA card; PulseAudio Droid then exposed physical audio sinks and a microphone source. Actual sound remains unverified. Camera dependencies have advanced to a missing `android.hidl.base@1.0.so`; GNSS and DPM remain unresolved.

The full [checkpoint and resume instructions](docs/session-checkpoint-2026-12-18.md) record tested changes, local transfer archives, remaining failures and the USB Telnet recovery procedure. These changes are not yet automatically staged by the build scripts.

## Next milestones

- Validate a persistent boot with the exact working PID_NS-enabled kernel and a stable touchscreen device path; preserve the matching configuration.
- Persist ADSP/zram initialization; verify audible playback, recording, camera capture, Wi-Fi, Bluetooth, modem, GNSS, sensors and power management.
- Integrate the validated kernel configuration, TTY changes, matching modules and Android userspace fixes into the HAL/RPM build.
- Fix the recovery installer and make the complete alpha build reproducible from a clean checkout.
- Validate a persistent normal boot and the recovery procedure before publishing test builds.

## Safety

No public installer or firmware is supplied. Local alpha ZIPs and boot images are experimental and may bootloop. Do not flash Vince or Lavender images on Whyred. Do not downgrade MIUI or touch bootloader, modem, persist or calibration partitions. Preserve TWRP and fastboot access; anti-rollback state is unknown. Never publish local phone backups.

Upstream code remains in its respective repositories and retains its own licences.
