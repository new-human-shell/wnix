"""Append ix to firmware, leaving existing boot managers alone."""
import fcntl
import os
import re
import subprocess
import sys
from pathlib import Path

from xp_storage import ESP_TYPE, InstallError, Partition, properties, run

LOADER = "/EFI/ix/ix.efi"
EFIVARS = Path("/sys/firmware/efi/efivars")


def firmware():
    # efibootmgr prints either HD(...)/File(\EFI\...) or HD(...)/\EFI\...
    text = run("efibootmgr", "-v", capture=True)
    order = re.search(r"^BootOrder: *([\da-f]{4}(?:,[\da-f]{4})*)$", text, re.I | re.M)
    current = re.search(r"^BootCurrent: ([\da-f]{4})$", text, re.I | re.M)
    entries = {}
    for number, active, line in re.findall(r"^Boot([\da-f]{4})([ *]) (.*)$", text, re.I | re.M):
        match = re.search(r"HD\(\d+,GPT,([\da-f-]+),[^)]*\)/(?:File\()?([\\/][^\s)]+\.efi)(?=[)\s]|$)",
                          line, re.I)
        uuid, file = match.groups() if match else ("", "")
        entries[number.upper()] = (active == "*", uuid.lower(), file.replace("\\", "/").lower())
    return (order[1].upper().split(",") if order else [],
            current[1].upper() if current else None, entries)


def default_option(order, entries):
    return next((key for key in order if key in entries and entries[key][0]), None)


def default_esp():
    """Identify the shared ESP in the chooser, including when booted from USB."""
    if not EFIVARS.is_dir():
        return None
    try:
        order, _, entries = firmware()
    except (OSError, subprocess.CalledProcessError, UnicodeError):
        return None
    option = default_option(order, entries)
    return entries[option][1] if option and entries[option][1] else None


def register(part, order, entries):
    def find_ix():
        return next((key for key, (_, uuid, file) in entries.items()
                     if uuid == part.partuuid and file == LOADER.lower()), None)

    number = find_ix()
    if not number:
        disk = properties((part.sys.parent / "uevent").read_text())["DEVNAME"]
        index = (part.sys / "partition").read_text().strip()
        run("efibootmgr", "--quiet", "--create-only", "--disk", "/dev/" + disk,
            "--part", index, "--label", "ix", "--loader", LOADER.replace("/", "\\"))
        order, _, entries = firmware()
        number = find_ix()
        if not number:
            raise InstallError("Could not read back the ix firmware entry")
    if not entries[number][0]:
        run("efibootmgr", "--quiet", "--bootnum", number, "--active")
    if number not in order:
        if not order and (EFIVARS / "BootOrder-8be4df61-93ca-11d2-aa0d-00e098032b8c").exists():
            raise InstallError("Could not read the existing UEFI boot order")
        run("efibootmgr", "--quiet", "--bootorder", ",".join([*order, number]))
    print(f"UEFI firmware entry: ix (Boot{number})")


def main(esp, device):
    part = Partition.read(device)
    if part.gpt_type != ESP_TYPE:
        raise InstallError(f"{device} is not a GPT EFI System Partition")
    # Serialize firmware updates even when two installs use different ESPs.
    lock = os.open(EFIVARS, os.O_RDONLY)
    fcntl.flock(lock, fcntl.LOCK_EX)
    order, _, entries = firmware()
    # The ix ISO publishes its own GRUB snippet alongside Limine. Keep other
    # operating systems' configuration files byte-for-byte intact.
    register(part, order, entries)


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]), sys.argv[2])
    except (InstallError, OSError, subprocess.CalledProcessError, KeyError) as error:
        sys.exit(f"xp: {error}")
