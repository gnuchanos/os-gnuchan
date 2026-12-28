#!/bin/sh
set -eu

if [ "$#" -lt 2 ]; then
    printf 'usage: %s OS_ROOT REPOSITORIES_DIR [--fetch] [PROGRAM...]\n' "$0" >&2
    exit 2
fi
OS_ROOT=$1
REPOSITORIES_DIR=$2
shift 2
DISTRO=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
MANIFEST="$DISTRO/programs.tsv"
fetch=0
if [ "${1:-}" = --fetch ]; then
    fetch=1
    shift
fi
if [ "$#" -eq 0 ]; then
    set -- $(cut -f 1 "$MANIFEST")
fi

has_entrypoint() {
    directory=$1
    entries=$2
    for entry in $entries; do
        [ ! -f "$directory/$entry" ] || return 0
    done
    return 1
}

for program do
    row=$(awk -F '\t' -v name="$program" '$1 == name { print $2 "\t" $3; exit }' "$MANIFEST")
    [ -n "$row" ] || { printf 'Unknown program: %s\n' "$program" >&2; exit 1; }
    repo=${row%%"$(printf '\t')"*}
    entries=${row#*"$(printf '\t')"}
    destination="$REPOSITORIES_DIR/$program"
    if [ -d "$destination" ]; then
        has_entrypoint "$destination" "$entries" || {
            printf 'Incomplete staged checkout: %s (expected %s)\n' "$program" "$entries" >&2
            exit 1
        }
        continue
    fi
    for sibling in "$repo" "$program"; do
        checkout="$OS_ROOT/../$sibling"
        if has_entrypoint "$checkout" "$entries"; then
            mkdir -p "$REPOSITORIES_DIR" "$destination"
            # Keep source and local edits, while leaving generated outputs behind.
            tar -C "$checkout" --exclude='./.git' --exclude='./build' \
                --exclude='./_temp' --exclude='./.venv' --exclude='__pycache__' \
                -cf - . | tar -C "$destination" -xf -
            printf '==> staged local %s from %s\n' "$program" "$checkout"
            break
        fi
    done
    if [ ! -d "$destination" ] && [ "$fetch" -eq 1 ]; then
        mkdir -p "$REPOSITORIES_DIR"
        base=${GNUCHAN_PROGRAMS_BASE:-https://github.com/${GNUCHAN_PROGRAMS_ORG:-gnuchanos}}
        if ! GIT_TERMINAL_PROMPT=0 git clone --depth 1 --quiet "$base/$repo.git" "$destination" </dev/null; then
            printf 'Could not fetch %s\n' "$program" >&2
            exit 1
        fi
        rm -rf "$destination/.git"
        printf '==> staged remote %s\n' "$program"
    fi
done
