#!/usr/bin/env bash
set -eu
if [[ ${EUID} -ne 0 ]]; then
    echo "Root yetkisi gerekli. sudo $0 [--restore YEDEK_DIZINI]" >&2
    exit 1
fi
exec python3 - "$@" <<'PYTHON'
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

parser = argparse.ArgumentParser(description="GnuChanOS sistem adını geçici olarak uygular.")
parser.add_argument("--restore", type=Path, metavar="YEDEK_DIZINI")
args = parser.parse_args()
backup_root = Path("/var/backups/gnuchanos-branding")
paths = [
    Path("/usr/lib/os-release"),
    Path("/etc/os-release"),
    Path("/etc/lsb-release"),
    Path("/etc/issue"),
    Path("/etc/issue.net"),
    Path("/etc/motd"),
]

def remove(path):
    if path.is_symlink() or path.exists():
        path.unlink()

def restore(directory):
    manifest = json.loads((directory / "manifest.json").read_text())
    for path in paths:
        saved = directory / str(paths.index(path))
        if manifest[str(path)]:
            remove(path)
            if saved.is_symlink():
                path.symlink_to(os.readlink(saved))
            else:
                shutil.copy2(saved, path)
        else:
            remove(path)

def write(path, content):
    fd, temporary = tempfile.mkstemp(prefix=".gnuchanos-", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)

if args.restore:
    directory = args.restore.resolve()
    if directory.parent != backup_root.resolve() or directory.stat().st_uid != 0:
        sys.exit("Geçersiz yedek dizini.")
    restore(directory)
    print(f"Önceki dosyalar geri yüklendi: {directory}")
    sys.exit(0)

# Beklenmeyen bağlantılara yazmayı önle.
for path in paths:
    if path.is_symlink() and not (
        path == Path("/etc/os-release") and path.resolve() == Path("/usr/lib/os-release")
    ):
        sys.exit(f"Beklenmeyen sembolik bağlantı, işlem durduruldu: {path}")

release = Path("/usr/lib/os-release")
if not release.is_file():
    sys.exit("/usr/lib/os-release bulunamadı.")
original = release.read_text(encoding="utf-8")
if 'ID=debian' not in original and 'ID=gnuchanos' not in original:
    sys.exit("Bu betik Debian tabanlı GnuChanOS için hazırlanmıştır.")

pretty = "GnuChanOS GNU/Linux (Based on Debian 13)"
identity = f"""PRETTY_NAME="{pretty}"
NAME="GnuChanOS"
VERSION="1.0"
VERSION_ID="1.0"
VERSION_CODENAME=trixie
ID=gnuchanos
ID_LIKE=debian
DEBIAN_CODENAME="13"
HOME_URL="https://github.com/gnuchanos/GnuchanOS"
SUPPORT_URL="https://github.com/gnuchanos/GnuchanOS"
BUG_REPORT_URL="https://github.com/gnuchanos/GnuchanOS/issues"
"""
changes = {release: identity}
if not Path("/etc/os-release").is_symlink():
    changes[Path("/etc/os-release")] = identity
changes[Path("/etc/lsb-release")] = (
    'DISTRIB_ID=GnuChanOS\nDISTRIB_RELEASE=1.0\n'
    'DISTRIB_CODENAME=trixie\n'
    f'DISTRIB_DESCRIPTION="{pretty}"\n'
)
for path in paths[3:]:
    if path.is_file():
        old = path.read_text(encoding="utf-8")
        new = old.replace("Debian GNU/Linux 13 (trixie)", pretty)
        new = new.replace("Debian GNU/Linux", pretty)
        if new != old:
            changes[path] = new

changes = {
    path: content for path, content in changes.items()
    if not path.exists() or path.read_text(encoding="utf-8") != content
}
if not changes:
    print("GnuChanOS kimliği zaten güncel.")
    sys.exit(0)

backup_root.mkdir(parents=True, exist_ok=True, mode=0o700)
directory = Path(tempfile.mkdtemp(prefix="backup-", dir=backup_root))
manifest = {}
for index, path in enumerate(paths):
    exists = path.exists() or path.is_symlink()
    manifest[str(path)] = exists
    if exists:
        saved = directory / str(index)
        if path.is_symlink():
            saved.symlink_to(os.readlink(path))
        else:
            shutil.copy2(path, saved)
(directory / "manifest.json").write_text(json.dumps(manifest))
try:
    for path, content in changes.items():
        write(path, content)
        print(f"Güncellendi: {path}")
except Exception:
    restore(directory)
    raise
print(f"Yedek: {directory}")
print(f"Geri almak için: sudo {sys.argv[0] if sys.argv[0] != '-' else 'fix-gnuchanos-branding.sh'} --restore {directory}")
PYTHON
