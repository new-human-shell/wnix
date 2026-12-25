"""The wnix live medium. Every install uses its own empty UEFI disk."""

import contextlib
import fcntl
import getpass
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import termios
import tty


GIB = 1024**3
MIN_DISK = 32 * GIB
ROOT = "/dev/mapper/wnix-root"
LAYOUT = """label: gpt
size=1GiB, type=U, name=wnix-esp
type=L, name=wnix-root
"""


class InstallError(Exception):
    pass


def run(*args, data=None, capture=False):
    return subprocess.run(args, check=True, input=data, text=True,
                          stdout=subprocess.PIPE if capture else None).stdout


def inventory():
    fields = "PATH,MAJ:MIN,TYPE,SIZE,MODEL,SERIAL,RO,FSTYPE,PTTYPE,MOUNTPOINTS,PARTLABEL"
    out = run("lsblk", "--json", "--bytes", "--tree", "-o", fields, capture=True)
    return json.loads(out)["blockdevices"]


def blank(disk):
    return (disk["type"] == "disk" and not disk["ro"] and disk["size"] >= MIN_DISK
            and not disk["pttype"] and not disk["fstype"]
            and not disk.get("children") and not any(disk["mountpoints"]))


def signature_free(path):
    return not run("wipefs", "--no-act", "--noheadings", "--output", "TYPE",
                   path, capture=True).strip()


def candidates():
    disks = {}
    for disk in inventory():
        if not blank(disk) or not signature_free(disk["path"]):
            continue
        sysfs = Path("/sys/dev/block") / disk["maj:min"]
        if any((sysfs / "holders").iterdir()):
            continue
        # diskseq changes even when a replacement gets the same /dev name.
        disk["sequence"] = (sysfs / "diskseq").read_text().strip()
        disks[disk["path"]] = disk
    return disks


def check_target(selected):
    if not Path("/sys/firmware/efi").exists():
        raise InstallError("Boot this USB in UEFI mode to install wnix.")
    for path in (ROOT, "/dev/disk/by-partlabel/wnix-root", "/dev/disk/by-partlabel/wnix-esp"):
        if os.path.lexists(path):
            raise InstallError(f"Already present: {path}. Disconnect the other wnix disk.")
    if candidates().get(selected["path"]) != selected:
        raise InstallError("The disk changed or became busy. No changes made.")


def partition(selected):
    check_target(selected)
    path = selected["path"]
    run("sfdisk", "--lock=yes", "--wipe=never", "--wipe-partitions=never", path, data=LAYOUT)
    run("udevadm", "settle")
    disks = [disk for disk in inventory() if disk["path"] == path]
    if len(disks) != 1:
        raise InstallError("The selected disk disappeared.")
    parts = {p["partlabel"]: p for p in disks[0].get("children", [])}
    if set(parts) != {"wnix-esp", "wnix-root"}:
        raise InstallError("The new GPT could not be read.")
    for label, part in parts.items():
        if (part["type"] != "part" or part.get("children") or any(part["mountpoints"])
                or not signature_free(part["path"])
                or not (Path("/dev/disk/by-partlabel") / label).samefile(part["path"])):
            raise InstallError(f"Unexpected data or device for {label}. Stopping before format.")
    return parts["wnix-esp"]["path"], parts["wnix-root"]["path"]


def requirement(system):
    paths = run("nix", "--extra-experimental-features", "nix-command", "path-info",
                "--recursive", "--size", system, capture=True).splitlines()
    size = sum(int(path.split()[-1]) for path in paths)
    # One GiB for EFI, then room for the source, metadata and the first update.
    return max(MIN_DISK, size + 5 * GIB), len(paths)


def copy_system(system, target, count):
    log = Path("/run/wnix-install.log")
    command = ["nixos-install", "--root", target, "--system", system,
               "--no-channel-copy", "--no-root-passwd", "--substituters", ""]
    copied = 0
    with log.open("w") as output, subprocess.Popen(
        command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT
    ) as process:
        for line in process.stdout:
            output.write(line)
            if line.startswith("copying path "):
                copied += 1
                if copied == 1 or copied % 20 == 0 or copied == count:
                    print(f"\r        {copied} / {count} store paths", end="", flush=True)
            if line.startswith("installing the boot loader"):
                print("\n        Installing the wnix EFI boot loader", flush=True)
    if process.returncode:
        print("\n" + "\n".join(log.read_text().splitlines()[-8:]))
        raise InstallError(f"Installation failed. See {log}.")


def deploy(system, source, selected, password, count):
    print("\n  1/3   Preparing the EFI partition and encrypted Double Unix volume", flush=True)
    esp, data = partition(selected)
    run("mkfs.fat", "-F", "32", "-n", "WNIXEFI", esp)
    run("cryptsetup", "luksFormat", "--type", "luks2", "--batch-mode",
        "--key-file", "-", data, data=password)

    with contextlib.ExitStack() as cleanup:
        run("cryptsetup", "open", "--key-file", "-", data, "wnix-root", data=password)
        cleanup.callback(run, "cryptsetup", "close", "wnix-root")
        run("mkfs.btrfs", "-L", "wnix", ROOT)
        target = Path(tempfile.mkdtemp(prefix="wnix-", dir="/run"))
        cleanup.callback(target.rmdir)
        run("mount", "-o", "compress=zstd,noatime", ROOT, target)
        cleanup.callback(run, "umount", target)
        (target / "boot").mkdir()
        run("mount", "-o", "umask=0077", esp, target / "boot")
        cleanup.callback(run, "umount", target / "boot")
        print("\n  2/3   Installing wnix from the Nix store on this USB", flush=True)
        copy_system(system, target, count)

        print("\n  3/3   Setting your login and leaving you the source in /etc/nixos", flush=True)
        run("nixos-enter", "--root", target, "--silent", "--",
            "/run/current-system/sw/bin/chpasswd", data=f"wnix:{password}\n")
        config = target / "etc/nixos"
        config.mkdir(exist_ok=True)
        run("cp", "-a", f"{source}/.", config)
        run("chmod", "-R", "u+w", config)
        if not (target / "boot/EFI/BOOT/BOOTX64.EFI").is_file():
            raise InstallError("The dedicated EFI boot loader is missing.")


def ask_password():
    print("\n  One password unlocks this disk and signs you in as wnix.")
    print("  Use at least 10 characters on a US keyboard.")
    while True:
        password = getpass.getpass("  Password: ")
        if not password:
            return None
        if len(password) < 10 or not password.isascii() or not password.isprintable():
            continue
        if password == getpass.getpass("  Repeat password: "):
            return password
        print("  Passwords differ. Try again.")


def install(system, source):
    needed, count = requirement(system)
    minimum = (needed + GIB - 1) // GIB
    print(f"\n  Only blank disks of at least {minimum} GiB appear here. Enter cancels.")
    disks = {path: d for path, d in candidates().items() if d["size"] >= minimum * GIB}
    for name, disk in disks.items():
        print(f'    {name}    {disk["size"] // GIB} GiB    {disk["model"] or ""}    {disk["serial"] or ""}')
    if not disks:
        raise InstallError("No blank disk available. The live desktop is still available.")
    path = input("\n  Target disk (full path): ").strip()
    if not path:
        return
    if path not in disks:
        raise InstallError("Select an empty disk from the list.")
    selected = disks[path]
    check_target(selected)
    password = ask_password()
    if not password:
        return
    print(f"\n  wnix / Double Unix will erase all of {path}.")
    print("  GPT   /   1 GiB EFI   /   LUKS2 + Btrfs   /   systemd-boot")
    approval = f"erase {path}"
    if input(f"  Type {approval} to continue: ") != approval:
        print("  Cancelled. Nothing changed.")
        return
    deploy(system, source, selected, password, count)
    print("\n  Installation complete. Sign in to wnix as wnix.")
    print("  This is Double Unix. Coming soon: ιχ, the second coming of unix.")
    print("  Remove the USB when the machine restarts.")
    if not input("  Reboot now? [Y/n] ").lower().startswith("n"):
        run("systemctl", "--no-block", "reboot")


def welcome():
    print("""\033[2J\033[H
  \033[1;36m                _
  __      ___ __ (_)_  __
  \\ \\ /\\ / / '_ \\| \\ \\/ /
   \\ V  V /| | | | |>  <
    \\_/\\_/ |_| |_|_/_/\\_\\\033[0m    Double Unix

  unix -> nix -> ix
  \033[1;33mComing soon: ιχ\033[0m

  This is wnix. It foretells the arrival of a different OS.
  ιχ: the second coming of unix.

  \033[1;36m[Enter]\033[0m   Install wnix    Encrypted, offline, on a blank disk
  \033[1;36m[Space]\033[0m   Just try        Start the wnix desktop from this USB

  [s] Shell    [q] Power off
""")
    print("  Choice [Enter/Space/t/s/q] ", end="", flush=True)
    fd = sys.stdin.fileno()
    old = tty.setcbreak(fd)
    try:
        return sys.stdin.read(1).lower()
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)
        print()


def main(system, source):
    if os.geteuid() or not sys.stdin.isatty() or not Path("/iso/nix-store.squashfs").is_file():
        sys.exit("Run sudo wnix-install in a terminal on the wnix live medium.")
    with open("/run/wnix-install.lock", "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        while True:
            try:
                key = welcome()
                if key in ("\r", "\n"):
                    install(system, source)
                elif key in (" ", "t"):
                    run("systemctl", "--no-block", "start", "greetd.service")
                    return
                elif key == "s":
                    subprocess.run(["/run/current-system/sw/bin/bash", "--login"])
                elif key == "q":
                    run("systemctl", "--no-block", "poweroff")
                    return
            except (InstallError, OSError, subprocess.CalledProcessError, KeyboardInterrupt) as error:
                print(f"\n  wnix stopped. {error}")
                input("  Press Enter to return to the menu. ")


if __name__ == "__main__":
    main(*sys.argv[1:])
