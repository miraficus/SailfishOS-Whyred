# Sailfish OS for Xiaomi Redmi Note 5 / Pro (whyred)

Experimental revival of the community adaptation. **No flashable ROM yet. Do not flash intermediate build outputs.**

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

The HAL and device configuration packaging stages have succeeded on the developer's machine. The configuration preparation script pins droid-hal-configs to 41cd1d9, the known working revision for this build; the scripted setup itself is not yet tested on a fresh checkout. Middleware, image creation and device boot are not yet validated. The preparation script has been checked for syntax and repeatable patch application, not for a complete fresh build.

## Next milestones

- Package middleware and version RPMs.
- Produce and review a device-specific recovery ZIP and its matching Android base.
- Test boot on actual Whyred hardware, then test each subsystem.

## Safety

No installer or firmware is supplied. Do not flash Vince or Lavender images on Whyred. Do not downgrade MIUI or touch bootloader, modem, persist or calibration partitions. Preserve TWRP and fastboot access; anti-rollback state is unknown. Never publish local phone backups.

Upstream code remains in its respective repositories and retains its own licences.
