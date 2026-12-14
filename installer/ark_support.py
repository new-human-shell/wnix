"""Shared configuration-repository and target setup for Ark."""

import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def repository_url(url):
    match = re.fullmatch(
        r"(?:https://github\.com/)?([a-z0-9][a-z0-9-]*)/([a-z0-9_.-]+)/?",
        url.strip(),
        re.IGNORECASE | re.ASCII,
    )
    if not match:
        raise ValueError("Enter a GitHub owner/repository or an https://github.com/ URL.")
    owner, repo = match.groups()
    repo = repo.removesuffix(".git")
    if not re.search(r"[a-zA-Z0-9_-]", repo):
        raise ValueError("Enter a valid GitHub repository name.")
    return f"https://github.com/{owner}/{repo}.git"


def repository_path(destination):
    parts = destination.split("/")
    if (parts[0] != "" or len(parts) < 2 or any(p in {"", ".", ".."} for p in parts[1:])
            or any(ord(c) < 32 or ord(c) == 127 for c in destination)):
        raise ValueError("Enter an absolute repository path inside the installed system.")
    if (parts[1] in {"boot", "dev", "nix", "proc", "run", "sys"}
            or parts[1:3] == ["etc", "nixos"]):
        raise ValueError("Choose a repository path outside the system and boot directories.")
    return parts[1:]


def check_repository(url, destination):
    if not (url or destination):
        return None
    return repository_url(url), repository_path(destination)


def target_path(root, parts):
    path = root.joinpath(*parts)
    if path.resolve() != path:
        raise ValueError(f"Use a target path without symbolic links: /{'/'.join(parts)}.")
    return path


def git(*arguments):
    env = {
        **os.environ, "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_TERMINAL_PROMPT": "0",
    }
    result = subprocess.run(
        ["@git@", "-c", "core.hooksPath=/dev/null", *arguments],
        env=env, text=True, capture_output=True,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "Git could not access the repository.")


def check_remote(repository):
    if repository:
        git("ls-remote", "--", repository[0])


def check_destination(root, repository):
    if repository:
        path = target_path(root, repository[1])
        if path.exists():
            raise ValueError(f"The target already contains /{'/'.join(repository[1])}.")


def install_source(root):
    etc = target_path(root, ["etc", "nixos"])
    etc.mkdir(parents=True, exist_ok=True)
    if not (etc / "ark").exists():
        shutil.copytree("@source@", etc / "ark")
        for parent, _, files in os.walk(etc / "ark"):
            Path(parent).chmod(0o755)
            for filename in files:
                path = Path(parent, filename)
                path.chmod(path.stat().st_mode | 0o200)


def clone_repository(root, repository, username):
    if not repository:
        return
    check_destination(root, repository)
    url, parts = repository
    path = target_path(root, parts)
    for entry in (root / "etc/passwd").read_text(encoding="utf-8").splitlines():
        login, _, uid, gid, *_ = entry.split(":")
        if login == username:
            owner = int(uid), int(gid)
            break
    else:
        raise RuntimeError(f"Could not find the installed account {username}.")

    missing = []
    for directory in path.parents:
        if directory.exists():
            break
        missing.append(directory)
    for directory in reversed(missing):
        directory.mkdir()
        os.chown(directory, *owner)

    with tempfile.TemporaryDirectory(prefix=".ark-", dir=path.parent) as staging:
        checkout = Path(staging, "checkout")
        git("clone", "--", url, str(checkout))
        for parent, directories, files in os.walk(checkout):
            os.chown(parent, *owner)
            for name in directories + files:
                os.chown(Path(parent, name), *owner, follow_symlinks=False)
        subprocess.run(["mv", "-T", "--no-clobber", str(checkout), str(path)], check=True)
        if checkout.exists():
            raise ValueError(f"The target already contains /{'/'.join(parts)}.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=["source", "preflight", "check", "clone"])
    parser.add_argument("root", type=Path)
    parser.add_argument("url", nargs="?", default="")
    parser.add_argument("destination", nargs="?", default="")
    parser.add_argument("username", nargs="?", default="")
    args = parser.parse_args()
    try:
        repo = check_repository(args.url, args.destination)
        if args.action == "source":
            install_source(args.root)
        elif args.action == "preflight":
            check_destination(args.root, repo)
            check_remote(repo)
        elif args.action == "check":
            check_destination(args.root, repo)
        else:
            clone_repository(args.root, repo, args.username)
    except (OSError, ValueError, RuntimeError, subprocess.CalledProcessError) as error:
        parser.exit(1, f"Ark: {error}\n")


if __name__ == "__main__":
    main()
