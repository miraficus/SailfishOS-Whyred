#!/usr/bin/env bash
# Run on the Linux build host, not on the phone.
set -euo pipefail
umask 077
if (( $# != 4 )); then
    echo "Usage: bash $0 KERNEL_SOURCE KERNEL_OUTPUT BOOT_IMAGE NEW_BACKUP_DIR" >&2
    exit 2
fi
src=$1
out=$2
boot=$3
dest=$4
base=2e69f2ae550d
for f in "$out/.config" "$out/arch/arm64/boot/Image.gz-dtb" "$boot"; do
    test -f "$f" || { echo "Missing: $f" >&2; exit 1; }
done
git -C "$src" rev-parse --verify "$base^{commit}" >/dev/null
mkdir -p "$(dirname "$dest")"
mkdir "$dest" # Refuse to overwrite an existing backup.
cp "$out/.config" "$dest/kernel.config"
cp "$out/arch/arm64/boot/Image.gz-dtb" "$dest/Image.gz-dtb"
cp "$boot" "$dest/hybris-test-boot.img"
git -C "$src" rev-parse HEAD > "$dest/kernel-commit.txt"
git -C "$src" log --oneline "$base..HEAD" > "$dest/kernel-commits.txt"
git -C "$src" diff --binary "$base" HEAD > "$dest/kernel-committed.patch"
git -C "$src" diff --binary HEAD > "$dest/kernel-uncommitted.patch"
git -C "$src" status --short > "$dest/kernel-status.txt"
git -C "$src" remote -v > "$dest/kernel-remotes.txt"
if [ -f "$out/include/config/kernel.release" ]; then
    cp "$out/include/config/kernel.release" "$dest/kernel.release"
fi
# Whyred uses the legacy Android boot header. Verify the copied kernel against
# the selected boot image; the live config must still be checked separately.
python3 - "$dest" <<'PY' | tee "$dest/boot-kernel-check.txt"
import pathlib, struct, sys
p = pathlib.Path(sys.argv[1])
boot = (p / "hybris-test-boot.img").read_bytes()
kernel = (p / "Image.gz-dtb").read_bytes()
if boot[:8] != b"ANDROID!" or len(boot) < 44:
    print("UNVERIFIED: unrecognized boot image header")
else:
    size = struct.unpack_from("<I", boot, 8)[0]
    page = struct.unpack_from("<I", boot, 36)[0]
    if page < 512 or page + size > len(boot):
        print("UNVERIFIED: unexpected legacy boot image layout")
    elif boot[page:page + size] == kernel:
        print("MATCH: selected boot image contains the backed-up kernel")
    else:
        print("MISMATCH: build output differs from the selected boot image; preserve both")
PY
(cd "$dest" && sha256sum -- * > SHA256SUMS)
echo "Backup saved locally: $dest"
echo "Check boot-kernel-check.txt and compare kernel.config with the live /proc/config.gz."
