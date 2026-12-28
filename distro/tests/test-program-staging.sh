#!/bin/sh
set -eu

DISTRO=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
mkdir -p "$work/os-gnuchan" "$work/GnuChanDesktop/src" "$work/GnuChanDesktop/build" "$work/remotes"
printf '# test entrypoint\n' > "$work/GnuChanDesktop/src/makefile.py"
: > "$work/GnuChanDesktop/build/generated"
git -C "$work/GnuChanDesktop" init -q
git -C "$work/GnuChanDesktop" add src/makefile.py
git -C "$work/GnuChanDesktop" -c user.name=Test -c user.email=test@example.invalid commit -qm fixture
git clone -q --bare "$work/GnuChanDesktop" "$work/remotes/GnuChanDesktop.git"

sh "$DISTRO/stage-program-checkouts.sh" "$work/os-gnuchan" "$work/local" GnuChanDesktop
[ -f "$work/local/GnuChanDesktop/src/makefile.py" ]
[ ! -e "$work/local/GnuChanDesktop/.git" ]
[ ! -e "$work/local/GnuChanDesktop/build" ]
sh "$DISTRO/validate-program-checkouts.sh" "$work/local" GnuChanDesktop

mkdir -p "$work/empty/os-gnuchan"
GNUCHAN_PROGRAMS_BASE="file://$work/remotes" \
    sh "$DISTRO/stage-program-checkouts.sh" "$work/empty/os-gnuchan" "$work/remote" --fetch GnuChanDesktop
[ -f "$work/remote/GnuChanDesktop/src/makefile.py" ]
[ ! -e "$work/remote/GnuChanDesktop/.git" ]
mkdir -p "$work/incomplete/GnuChanDesktop"
if sh "$DISTRO/stage-program-checkouts.sh" "$work/os-gnuchan" "$work/incomplete" GnuChanDesktop; then
    printf 'Incomplete checkout unexpectedly accepted\n' >&2
    exit 1
fi
printf 'Program staging tests passed\n'
