#!/usr/bin/env bash
set -euo pipefail
if [ "$#" -ne 1 ]; then echo "Usage: $0 ANDROID_ROOT" >&2; exit 2; fi
project="$(cd "$(dirname "$0")/.." && pwd)"
command -v repo >/dev/null
mkdir -p "$1"
cd "$1"
if [ ! -d .repo ] && [ -n "$(ls -A)" ]; then
    echo "Use a new empty directory for the Android tree" >&2; exit 1
fi
repo init -u https://github.com/mer-hybris/android.git -b hybris-16.0 --depth=1
mkdir -p .repo/local_manifests
cp "$project/manifests/whyred.xml" .repo/local_manifests/whyred.xml
repo sync -c -j4 --no-clone-bundle
for p in rpm hybris/droid-configs hybris/droid-hal-version-whyred; do
    git -C "$p" submodule update --init --recursive
done
repo manifest -r -o whyred-resolved.xml
