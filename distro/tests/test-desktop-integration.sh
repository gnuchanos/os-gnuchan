#!/bin/sh
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DISTRO=$(CDPATH= cd -- "$HERE/.." && pwd)
OS_ROOT=$(CDPATH= cd -- "$DISTRO/.." && pwd)
CHECKOUT="$OS_ROOT/../GnuChanDesktop"
if [ ! -d "$CHECKOUT" ]; then
    printf 'GnuChanDesktop sibling checkout not found: %s\n' "$CHECKOUT" >&2
    exit 1
fi

WORK=$(mktemp -d "$HERE/.desktop-integration-work.XXXXXX")
trap 'rm -rf "$WORK"' EXIT HUP INT TERM

STAGE="$WORK/opt/gnuchanos"
DESTDIR="$WORK/root"
sh "$DISTRO/stage-program-checkouts.sh" "$OS_ROOT" "$STAGE/repos" GnuChanDesktop

[ -f "$STAGE/repos/GnuChanDesktop/src/makefile.py" ]
[ -f "$STAGE/repos/GnuChanDesktop/src/gnuchan_desktop_panel.c" ]
[ ! -e "$STAGE/repos/GnuChanDesktop/.git" ]

(
    cd "$STAGE/repos/GnuChanDesktop"
    DESTDIR="$DESTDIR" python3 src/makefile.py install
)

LAUNCHER="$DESTDIR/usr/local/bin/GnuChanDesktop"
DESKTOP_ENTRY="$DESTDIR/usr/share/applications/gnuchan-desktop-panel.desktop"
[ -x "$LAUNCHER" ]
[ ! -e "$DESTDIR/usr/local/bin/gnuchan-desktop-panel" ]
[ -f "$DESKTOP_ENTRY" ]
grep -Fxq 'Type=Application' "$DESKTOP_ENTRY"
grep -Fxq 'Name=GnuChan Desktop' "$DESKTOP_ENTRY"
grep -Fxq 'Exec=/usr/local/bin/GnuChanDesktop' "$DESKTOP_ENTRY"
grep -Fxq 'TryExec=/usr/local/bin/GnuChanDesktop' "$DESKTOP_ENTRY"
grep -Fxq 'Categories=Settings;DesktopSettings;' "$DESKTOP_ENTRY"
grep -Fxq 'Terminal=false' "$DESKTOP_ENTRY"

PATH="$DESTDIR/usr/local/bin:$PATH" GnuChanDesktop --version
grep -Fq 'python3-tk' "$DISTRO/config/package-lists/GnuchanOS.list.chroot"
grep -Fq 'feh' "$DISTRO/config/package-lists/GnuchanOS.list.chroot"
grep -Fq 'x11-xserver-utils' "$DISTRO/config/package-lists/GnuchanOS.list.chroot"
grep -Fq 'unsquashfs -f -d "$TARGET" "$SQUASHFS"' \
    "$DISTRO/installer/gnuchanos-install.sh"
grep -Fq '[ -x /usr/local/bin/GnuChanDesktop ]' \
    "$DISTRO/config/hooks/normal/9990-cleanup.hook.chroot"
grep -Fq '[ -f /usr/share/applications/gnuchan-desktop-panel.desktop ]' \
    "$DISTRO/config/hooks/normal/9990-cleanup.hook.chroot"
grep -Fq 'GnuChanWelcome' "$DISTRO/GnuChanPrograms.sh"
grep -Fq 'GnuChanWelcome' "$DISTRO/programs.tsv"
printf 'GnuChanDesktop staging and desktop-entry integration tests passed\n'
