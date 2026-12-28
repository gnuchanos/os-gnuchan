#!/bin/sh
set -eu
root=$(git rev-parse --show-toplevel)
hooks=$(git rev-parse --git-path hooks)
case "$hooks" in /*) ;; *) hooks="$PWD/$hooks" ;; esac
mkdir -p "$hooks"
if [ -e "$hooks/pre-push" ] || [ -L "$hooks/pre-push" ]; then
    printf 'Existing pre-push hook left unchanged: %s\n' "$hooks/pre-push" >&2
    exit 1
fi
cp "$root/distro/hooks/pre-push" "$hooks/pre-push"
chmod +x "$hooks/pre-push"
printf 'Installed pre-push hook\n'
