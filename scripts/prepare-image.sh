#!/usr/bin/env bash
# Run in Platform SDK after prepare-configs.sh, before --configs / --gg / --version.
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
cd "$1"
root="$PWD"
cd hybris/droid-configs
adapt=patterns/patterns-sailfish-device-adaptation-whyred.inc
config=patterns/patterns-sailfish-device-configuration-whyred.inc
spec=rpm/droid-config-whyred.spec
if [ ! -f "$adapt" ] || [ ! -f "$config" ]; then
    sed -i 's/^- pattern:sailfish-porter-tools$/- patterns-sailfish-device-tools/' patterns/jolla-configuration-whyred.yaml
    bash droid-configs-device/helpers/migrate_patterns.sh
    test -s "$adapt"
    test -s "$config"
    sed 's/@DEVICE@/whyred/g' \
        droid-configs-device/patterns/templates/patterns-sailfish-device-adaptation-@DEVICE@.inc > "$adapt"
fi
if ! grep -Fxq 'Requires: droid-hal-whyred-detritus' "$adapt"; then
    sed -i '/^Requires: droid-hal-version-whyred$/a Requires: droid-hal-whyred-detritus' "$adapt"
fi
for line in 'Provides: ofono-configs' 'Obsoletes: ofono-configs-binder'; do
    if ! grep -Fxq "$line" "$spec"; then
        sed -i "/^%include droid-configs-device\/droid-configs.inc/i $line" "$spec"
    fi
done

cd "$root/hybris/droid-hal-version-whyred"
rev=09c2745f7cd0eb5f5b941e97272914b03a9cadf2
if [ "$(git -C droid-hal-version rev-parse HEAD)" != "$rev" ]; then
    git -C droid-hal-version fetch origin master
    git -C droid-hal-version checkout --detach "$rev"
fi
sed -i 's/^%define have_vibrator 1/%define have_vibrator_native 1/' rpm/droid-hal-version-whyred.spec
echo "Prepared Whyred image packaging. Rebuild configuration and version RPMs."
