# Development checkpoint — 2026-12-18 (end of session)

This is a local, experimental hardware bring-up, not a release. The Android userspace remains LineageOS 16.0 / Android 9. The boot kernel is a separately built LineageOS 18.1-based 4.4.302 kernel. Do not assume a generated or permanently installed boot image works merely because it builds.

## Confirmed on the physical phone

- First-boot wizard completed, Lipstick homescreen and touch work (Synaptics event2 on this handset).
- Kernel `4.4.302-lineageos-gdede01ba9b65`, build #9, ran with `CONFIG_PID_NS=y`. With PID namespaces disabled, Sailjail/Firejail failed with clone EINVAL and apps did not launch. After enabling PID_NS, apps launch, including the camera UI (test bars, not a real preview).
- Vibrator works.
- `droid-reclaim-memory.service` waited indefinitely for swap. Manually configuring 1 GiB zram0, mkswap and swapon let it finish and systemd reported running. This was a runtime fix, not yet a persistent setup. Do not repeat mkswap on an already active swap device.
- ADSP was OFFLINING and /proc/asound/cards was empty. Verified the local kernel source drivers/soc/qcom/qdsp6v2/adsp-loader.c defines BOOT_CMD=1 and exposes /sys/kernel/boot_adsp/boot. With firmware partitions mounted, writing 1 once brought ADSP ONLINE and registered sdm660-snd-card plus the ALSA PCM/control devices. Some ASoC route warnings remain.
- Restoring /etc/pulse/default_sailfish.pa.d/droid.pa (temporarily moved to /root/droid.pa.disabled during debugging) and restarting user PulseAudio registered droid_card.primary, sink.primary_output, sink.deep_buffer and source.droid. Actual audible playback is **not confirmed**. Default sink/source initially remained sink.null/source.null; manually set primary_output/source.droid with output-speaker and 30% volume. The attempted paplay test selected WAV files but only OGG ringtones were found, so no file was actually played.
- Widevine DRM HAL process reported running after supplying android.hardware.drm@1.1.so; protected video playback has not been tested.

## Runtime Android additions

Targeted builds in the existing Ubuntu HABUILD SDK (not in phone telnet). Files were transferred over USB HTTP, installed in their matching system/vendor paths and ABIs, and the partitions remounted read-only. This is incremental local work, not yet integrated into the RPM/ZIP packaging.

- libstdc++.so (32/64), Bluetooth/GNSS/DRM 1.0 HIDL libraries; minisf/minimedia subsequently reported running.
- audio.primary.sdm660, audio.a2dp.default, audio.r_submix.default, audio.usb.default, audio HIDL 4.0 implementation/effect and 2.0 service; audio service still reported stopped at the checkpoint despite direct PulseAudio Droid card registration.
- android.hardware.camera.provider@2.4-service and -impl; camera.device@1.0/3.2/3.3/3.4-impl and camera.device@3.4-external-impl (32/64 as built).
- libtinyxml2, vendor.qti.hardware.camera.device@1.0, libyuv, libexif.
- android.frameworks.displayservice@1.0, android.hardware.gnss@1.1, android.hardware.drm@1.1.

Local transfer archives in whyred-bootlogs include audio-camera-hal.tar.gz, camera-extra.tar.gz, camera-deps2.tar.gz through camera-deps4.tar.gz and hal-deps5.tar.gz. Keep these, the system/vendor build outputs, and local configuration backups out of public Git history.

Latest camera provider error: camera.sdm660.so cannot load android.hidl.base@1.0.so. Check the actual Android 9 source/build outputs and ABI; do not copy an incompatible Android version or invent a symlink. Resolve direct and transitive blob dependencies before camera testing. GNSS still restarting; inspect fresh errors (GNSS 2.0 AOSP target is not present in this Android 9 tree). DPM service is still missing. Wi-Fi cannot be enabled. Bluetooth, calls, GPS, sensors and power management remain unverified.

## Resume audio tests

On the phone, as root, only if ADSP is not already online and the matching verified kernel exposes the boot node:
```sh
cat /sys/bus/msm_subsys/devices/subsys2/state
# Only after firmware mounts are ready, and if ADSP is not online:
echo 1 > /sys/kernel/boot_adsp/boot
sleep 10
cat /proc/asound/cards
```
Then as defaultuser (not root):
```sh
export XDG_RUNTIME_DIR=/run/user/100000
export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/100000/bus
export PULSE_SERVER=unix:/run/user/100000/pulse/native
systemctl --user restart --no-block pulseaudio.service
sleep 10
pactl set-default-sink sink.primary_output
pactl set-default-source source.droid
pactl set-sink-port sink.primary_output output-speaker
pactl set-sink-volume sink.primary_output 30%
paplay --device=sink.primary_output /usr/share/sounds/jolla-ringtones/stereo/jolla-alarm.ogg
```
Inspect audio HAL, ACDB and mixer logs if still silent. A persistent ADSP startup unit with firmware mount and audio ordering, and a persistent zram setup, remain TODO.

## USB Telnet recovery (Fedora host)

USB gadget remained enumerated and the phone UI was responsive, but ARP/ping failed when the USB interface had both 192.168.2.13 and 192.168.2.1. Resetting the interface restored ping and post-switch_root telnet. Replace IFACE with the current USB gadget interface (tested enp12s0u8u1). Never select the host LAN/Wi-Fi adapter.

```bash
IFACE=enp12s0u8u1
sudo nmcli device set "$IFACE" managed no
sudo ip link set "$IFACE" down
sudo ip -4 addr flush dev "$IFACE"
sudo ip -4 route flush dev "$IFACE"
sudo ip link set "$IFACE" up
sudo ip addr add 192.168.2.1/24 dev "$IFACE"
sudo ip neigh flush dev "$IFACE"
ping -c 4 192.168.2.15
telnet 192.168.2.15 2323
```

## Backup and boot handoff

The first-UI backup (VT fix, pre-PID_NS) was saved locally and its boot image matched its backed-up kernel. The later #9 PID_NS build is the preferred candidate for the current rootfs, but the exact boot image filename and permanent boot partition must be verified locally. Temporary successful boots are not evidence of a successful permanent flash. Keep the existing boot partition backup, exact successful boot image, live /proc/config.gz, Android images, build trees, transfer archives and live config locally. Test the exact saved Whyred Hybris image with fastboot boot before flashing only the boot partition if the owner chooses to do so. Never flash the older known bootloop image or an arbitrary Android boot.img. Preserve TWRP, userdata, system, vendor and firmware partitions.

The host build trees contain absolute paths in generated Ninja files, compiler config, SDK mounts and environment settings. Keep active HADK/kernel source and output trees at their existing paths until a deliberate relocation/rebuild; move logs and backups to an organized local project directory first. Record new paths and close SDK shells/HTTP servers before moving files. No raw phone backups or proprietary blobs should be committed to this repository.

## Priorities for the next session

1. Confirm a known-working persistent boot with PID namespaces; capture matching kernel configuration and image.
2. Persist ADSP/zram initialization and verify actual speaker/headphone/microphone playback.
3. Finish camera dependencies and test real preview/capture.
4. Bring up Wi-Fi, GNSS, modem, Bluetooth and power management; monitor remaining failed units.
5. Consolidate the tested kernel changes, HAL module list and rootfs overlays into repeatable build/packaging scripts; repair the recovery installer.
