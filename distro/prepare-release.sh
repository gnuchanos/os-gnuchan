#!/bin/sh
# Prepare one complete ISO for a GitHub release.
set -eu

if [ "$#" -ne 3 ]; then
    echo "Usage: sh prepare-release.sh BUILD_DIR VERSION RELEASE_DIR" >&2
    exit 2
fi

build_dir=$1
version=$2
release_dir=$3
case "$version" in
    ''|*[!a-zA-Z0-9._-]*)
        echo "Invalid release version: $version" >&2
        exit 2
        ;;
esac

set -- "$build_dir"/GnuchanOS-*.iso
if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
    echo "Expected exactly one GnuchanOS ISO in $build_dir" >&2
    exit 1
fi

iso=$1
size=$(stat -c %s "$iso")
# GitHub requires each release asset to be strictly under 2 GiB.
limit=2147483648
if [ "$size" -ge "$limit" ]; then
    echo "ISO is $size bytes. GitHub requires a file smaller than $limit bytes." >&2
    echo "Reduce the ISO size before publishing a single-file release." >&2
    exit 1
fi

mkdir -p "$release_dir"
name="GnuchanOS-$version-64bit.iso"
mv "$iso" "$release_dir/$name"
(
    cd "$release_dir"
    sha256sum "$name" > SHA256SUMS-64bit.txt
)
echo "Prepared $name ($size bytes)"
