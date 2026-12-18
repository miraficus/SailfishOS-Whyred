# Sailfish OS for Xiaomi Redmi Note 5 / Pro (whyred)

Experimental revival of the community adaptation, targeting **Sailfish OS 5.1.0.11 (Pispala), aarch64**.

**Development status (2026-12-18):** The Android HAL, adaptation RPMs, middleware and experimental recovery ZIP have been built. The Sailfish root filesystem has been installed on a real Whyred and reached the Hybris debug shell. Normal system boot is still blocked by kernel issues. There is no usable ROM or public release yet. Do not flash intermediate build outputs.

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
| Sailfish-compatible kernel that boots | In progress |
| Normal systemd startup and graphical UI | Not yet working |
| Hardware functionality (display, touch, audio, modem, Wi-Fi, Bluetooth, camera, sensors, power management) | Not yet verified |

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
| LineageOS 18.1 (4.4.302), Sailfish-modified config | TWRP / Hybris | Bootloop |

The TWRP-kernel experiment successfully performed the root filesystem switch and exposed a Mer Boat Loader shell. A systemd process was visible as PID 1, but systemd was offline and services were not running. The kernel lacked important features including devtmpfs, SYSVIPC, FHANDLE and VT, so this is not a successful full OS boot.

The experimental [LineageOS 18.1 kernel](https://github.com/LineageOS/android_kernel_xiaomi_sdm660/tree/lineage-18.1) (tested source revision `2e69f2ae550d`) builds with Clang 10, the Android aarch64 cross-binutils and GCC 9 for the ARM32 vDSO. A local vDSO Makefile correction makes the 32-bit compiler check its own support for `-Qunused-arguments`. The unmodified Whyred defconfig is a tested bootable baseline with that toolchain.

The Sailfish-modified config passes the mandatory mer-kernel-check requirements but fails to boot even with the known-working TWRP ramdisk. The primary config differences from the stock baseline are:

- Enable `DEVTMPFS` and `DEVTMPFS_MOUNT`, `FHANDLE`, `SYSVIPC` and associated IPC options.
- Enable `VT` and the virtual console dependencies.
- Enable `PPP_SYNC_TTY`.
- Disable `DUMMY`.
- Enable `SECURITY_SELINUX_BOOTPARAM` with default value 0 (experimental legacy Hybris boot configuration).

This points towards a kernel configuration regression rather than a rootfs packaging issue as the immediate blocker. The exact offending option is not yet known. The current experiment disables VT in the modified config and retests the kernel; VT is still a stated requirement of the kernel checker, so disabling it is a diagnostic step, not a final configuration.

An unchanged fastboot splash is not proof that the phone is still in fastboot: the Hybris USB/RNDIS debug gadget can enumerate as `18d1:d001` while the display retains that splash. Checking USB networking and the debug shell is more informative than relying solely on the screen. Kernel swap experiments use temporary `fastboot boot` images to keep the installed recovery available.

## Next milestones

- Isolate and fix the kernel configuration regression using the bootable LineageOS 18.1 Whyred defconfig as a control.
- Boot a Sailfish-compatible kernel and confirm devtmpfs, systemd startup, and the Android adaptation services through USB diagnostics.
- Integrate the validated kernel and matching modules into the HAL/RPM build.
- Fix the recovery installer and make the complete alpha build reproducible from a clean checkout.
- Bring up the graphical interface, then test individual hardware subsystems.
- Publish test builds only after the installation and recovery procedure has been validated.

## Safety

No public installer or firmware is supplied. Local alpha ZIPs and boot images are experimental and may bootloop. Do not flash Vince or Lavender images on Whyred. Do not downgrade MIUI or touch bootloader, modem, persist or calibration partitions. Preserve TWRP and fastboot access; anti-rollback state is unknown. Never publish local phone backups.

Upstream code remains in its respective repositories and retains its own licences.
