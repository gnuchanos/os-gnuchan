#!/usr/bin/env python3
"""Check the same default-branch install entrypoints that the ISO workflow uses."""
import argparse
import base64
import concurrent.futures
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent


def git(args, env, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, env=env, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=90)


def check(row, base, siblings, env):
    name, repository, entries = row
    url = f"{base.rstrip('/')}/{repository}.git"
    try:
        result = git(["ls-remote", "--symref", url, "HEAD"], env)
        if result.returncode:
            return name, "GitHub repository inaccessible; check repository name and credentials"
        heads = [line.split()[0] for line in result.stdout.splitlines()
                 if line.endswith("\tHEAD") and not line.startswith("ref:")]
        if not heads:
            return name, "default branch has no commit"
        sha = heads[0]
        sibling = siblings / repository
        if not (sibling / ".git").exists():
            sibling = siblings / name
        available = (sibling / ".git").exists() and git(
            ["cat-file", "-e", f"{sha}^{{commit}}"], env, sibling).returncode == 0
        with tempfile.TemporaryDirectory(prefix="gnuchan-check-") as tmp:
            if available:
                tree = sibling
            else:
                tree = Path(tmp) / "repo"
                clone = git(["clone", "--quiet", "--depth=1", "--filter=blob:none",
                             "--no-checkout", url, str(tree)], env)
                if clone.returncode:
                    return name, "could not inspect remote Git tree"
                actual = git(["rev-parse", "HEAD"], env, tree)
                if actual.returncode or actual.stdout.strip() != sha:
                    return name, "remote branch changed during check; retry"
            listing = git(["ls-tree", "-r", "--name-only", sha], env, tree)
            if listing.returncode:
                return name, "could not read remote Git tree"
            files = set(listing.stdout.splitlines())
            matches = [entry for entry in entries.split() if entry in files]
            if not matches:
                local = any((sibling / entry).is_file() for entry in entries.split())
                hint = "; local install file exists but is not in remote HEAD" if local else ""
                return name, f"missing {entries} in remote HEAD{hint}"
            entry = matches[0]
            content = git(["show", f"{sha}:{entry}"], env, tree)
            if content.returncode:
                return name, f"cannot read {entry}"
            if entry.endswith(".py"):
                try:
                    compile(content.stdout, entry, "exec")
                except SyntaxError as error:
                    return name, f"{entry} syntax error at line {error.lineno}"
        return name, None
    except (OSError, subprocess.TimeoutExpired):
        return name, "Git check failed or timed out"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--base-url", default="https://github.com/gnuchanos")
    parser.add_argument("--siblings", type=Path, default=ROOT.parent.parent)
    args = parser.parse_args()
    rows = [line.split("\t") for line in (ROOT / "programs.tsv").read_text().splitlines()
            if line and not line.startswith("#")]
    if not all(len(row) == 3 and all(row) for row in rows):
        raise SystemExit("Invalid programs.tsv")
    canonical = subprocess.run(["sh", str(ROOT / "GnuChanPrograms.sh"), "--list"],
                               text=True, capture_output=True, check=True).stdout.splitlines()
    if canonical != [row[0] for row in rows]:
        raise SystemExit("programs.tsv differs from GnuChanPrograms.sh --list")
    env = os.environ.copy()
    env["GIT_TERMINAL_PROMPT"] = "0"
    token = env.get("GNUCHAN_REPOS_TOKEN")
    if token:
        auth = base64.b64encode(f"x-access-token:{token}".encode()).decode()
        count = int(env.get("GIT_CONFIG_COUNT", "0"))
        env["GIT_CONFIG_COUNT"] = str(count + 1)
        env[f"GIT_CONFIG_KEY_{count}"] = "http.https://github.com/.extraheader"
        env[f"GIT_CONFIG_VALUE_{count}"] = f"AUTHORIZATION: basic {auth}"
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
        results = list(pool.map(lambda row: check(row, args.base_url, args.siblings, env), rows))
    errors = [(name, error) for name, error in results if error]
    for name, error in errors:
        print(f"FAIL {name}: {error}")
    print(f"Checked {len(results)} repositories, {len(errors)} failures")
    return bool(errors)


if __name__ == "__main__":
    raise SystemExit(main())
