#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
    printf 'usage: %s REPOSITORIES_DIR PROGRAM...\n' "$0" >&2
    exit 2
fi

repositories=$1
shift
failed=0
for program do
    checkout="$repositories/$program"
    if [ ! -d "$checkout" ]; then
        printf 'Missing repository checkout: %s\n' "$program" >&2
        failed=1
        continue
    fi
    case "$program" in
        GnuChanGUI) set -- setup.py ;;
        GnuChanBluetooth) set -- scripts/install.sh ;;
        GnuChanSound|GnuChanWelcome) set -- install.sh ;;
        GnuChanSoundRecord|GnuChanDesktop) set -- src/makefile.py ;;
        GnuChanFileManager|GnuChanDiskManager|GnuChanPlymouth) set -- makefile.py ;;
        *) set -- src/makefile.py makefile.py ;;
    esac
    found=0
    for entry do
        if [ -f "$checkout/$entry" ]; then
            found=1
            break
        fi
    done
    if [ "$found" -eq 0 ]; then
        printf 'No supported install entrypoint in %s (expected %s)\n' "$program" "$*" >&2
        failed=1
    fi
done
exit "$failed"
