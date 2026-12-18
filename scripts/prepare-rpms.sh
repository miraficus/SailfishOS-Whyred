#!/usr/bin/env bash
# Run inside the Ubuntu HABUILD SDK, after building the Android HAL.
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
cd "$1"
command -v python2 >/dev/null
test -f out/target/product/whyred/hybris-boot.img
test -f rpm/droid-hal-whyred.spec

dhd_revision=775f6c05123ca7e58422df1fcfd51943eb56920f
if [ "$(git -C rpm/dhd rev-parse HEAD)" != "$dhd_revision" ]; then
    git -C rpm/dhd fetch origin master
    git -C rpm/dhd checkout --detach "$dhd_revision"
fi

# Generate with Android 9's own Python 2 tool, outside the Sailfish RPM target.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
python2 build/make/tools/fs_config/fs_config_generator.py aidarray \
    system/core/libcutils/include/private/android_filesystem_config.h > "$tmp"
grep -q 'android_ids\[\]' "$tmp"
cp "$tmp" whyred-aidarray.h

# Apply the tested packaging fixes without resetting local source changes.
python2 - <<'PY'
import re

inc = 'rpm/dhd/droid-hal-device.inc'
with open(inc) as f:
    data = f.read()
old = ('    $ANDROID_ROOT/build/make/tools/fs_config/fs_config_generator.py aidarray \\\n'
       '        $ANDROID_ROOT/system/core/libcutils/include/private/android_filesystem_config.h \\\n'
       '        > generated_android_filesystem_config.h')
new = '    cp "$ANDROID_ROOT/whyred-aidarray.h" generated_android_filesystem_config.h'
if old not in data and new not in data:
    raise SystemExit('Unexpected droid-hal-device AID generator')
data = data.replace(old, new)
# Whyred has no standalone DTBO image. Never discard an actual DTBO payload.
import os
if os.path.exists('out/target/product/whyred/dtbo.img'):
    raise SystemExit('DTBO image present; review packaging manually')
data = data.replace('%files kernel-dtbo -f dtbo.files\n', '%files kernel-dtbo\n')
with open(inc, 'w') as f:
    f.write(data)

spec = 'rpm/droid-hal-whyred.spec'
with open(spec) as f:
    data = f.read()
start = '%define straggler_files \\\n'
if start not in data:
    raise SystemExit('No straggler_files definition')
prefix, rest = data.split(start, 1)
block, suffix = rest.split('%{nil}', 1)
remove = set(['/file_contexts.bin', '/init.qcom.class_core.sh',
              '/init.qcom.early_boot.sh', '/init.qcom.sensors.sh',
              '/init.qcom.sh', '/init.qcom.syspart_fixup.sh',
              '/init.qcom.usb.sh', '/property_contexts',
              '/selinux_version', '/service_contexts'])
entries = []
for line in block.splitlines():
    entry = line.strip().rstrip('\\').strip()
    if entry and entry not in remove and entry not in entries:
        entries.append(entry)
for entry in ['/bt_firmware', '/dsp', '/firmware', '/persist', '/product']:
    if entry not in entries:
        entries.append(entry)
with open(spec, 'w') as f:
    f.write(prefix + start + ''.join(e + '\\\n' for e in entries) + '%{nil}' + suffix)
PY

echo "Prepared Whyred RPM packaging. Return to the Sailfish Platform SDK to build."
