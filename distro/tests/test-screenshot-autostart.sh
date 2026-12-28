#!/bin/sh
set -eu

DISTRO=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM

# Exercise the exact normalization code used by the chroot hook.
awk '
    /^python3 - "\$WM_CONFIG" <<.PY./ { capture=1; next }
    capture && /^PY$/ { exit }
    capture { print }
' "$DISTRO/config/hooks/normal/0300-gnuchan-programs.hook.chroot" > "$work/normalize.py"
[ -s "$work/normalize.py" ]

for mode in legacy daemon missing duplicate; do
    {
        printf 'gcl_autostart.all = [\n'
        case "$mode" in
            legacy) printf '    "GnuChanScreenShoot",\n' ;;
            daemon) printf '    "GnuChanScreenShoot --daemon",\n' ;;
            duplicate) printf '    "GnuChanScreenShoot",\n    "GnuChanScreenShoot --daemon",\n' ;;
        esac
        printf '    "GnuChanWelcome --first-run",\n]\n'
    } > "$work/config"
    python3 "$work/normalize.py" "$work/config"
    [ "$(grep -Fc '"GnuChanScreenShoot --daemon"' "$work/config")" -eq 1 ]
    ! grep -Fq '"GnuChanScreenShoot"' "$work/config"
    [ "$(grep -Fc '"GnuChanWelcome --first-run"' "$work/config")" -eq 1 ]
    cp "$work/config" "$work/once"
    python3 "$work/normalize.py" "$work/config"
    cmp -s "$work/config" "$work/once"
done
grep -Fq '"GnuChanScreenShoot --daemon"'     "$DISTRO/config/hooks/normal/9990-cleanup.hook.chroot"
printf 'Screenshot autostart tests passed\n'
