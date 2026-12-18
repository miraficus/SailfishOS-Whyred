#!/usr/bin/env bash
# Run in Sailfish Platform SDK or HABUILD SDK before building --configs.
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
cd "$1"
root="$PWD/hybris/droid-configs"
test -f "$root/rpm/droid-config-whyred.spec"
dir="$root/droid-configs-device"
revision=41cd1d9dbe6f644c98478705a4d96e9eb3fe0a90
if [ -d "$dir" ] && [ "$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || true)" = "$dir" ]; then
    if [ "$(git -C "$dir" rev-parse HEAD)" != "$revision" ]; then
        git -C "$dir" fetch https://github.com/mer-hybris/droid-hal-configs.git master
        git -C "$dir" checkout --detach "$revision"
    fi
else
    # The historical Whyred repository vendors this directory. Clone first,
    # then preserve the original outside the device configuration tree.
    tmp=$(mktemp -d "$PWD/hybris/.whyred-configs-new.XXXXXX")
    git clone https://github.com/mer-hybris/droid-hal-configs.git "$tmp"
    git -C "$tmp" checkout --detach "$revision"
    if [ -e "$dir" ]; then
        backup=$(mktemp -d "$PWD/hybris/.whyred-configs-backup.XXXXXX")
        mv "$dir" "$backup/"
        echo "Original config tooling saved in $backup"
    fi
    mv "$tmp" "$dir"
fi
test -f "$dir/droid-configs.inc"
if grep -q '^BuildRequires:.*repomd-pattern-builder' "$dir/droid-configs.inc"; then
    echo "Unexpected old config tooling" >&2
    exit 1
fi
echo "Prepared Whyred configuration tooling for Sailfish OS 5.1."
