"""Register Wnix with UEFI and, when identifiable, the default boot manager."""
import fcntl
import os
import re
import stat
import subprocess
import sys
from contextlib import contextmanager
from pathlib import Path

from xp_storage import ESP_TYPE, InstallError, Partition, probe, properties, run, safe_label

LOADER = "/EFI/WnixOS/wnix.efi"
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
    def find_wnix():
        return next((key for key, (_, uuid, file) in entries.items()
                     if uuid == part.partuuid and file == LOADER.lower()), None)

    number = find_wnix()
    if not number:
        disk = properties((part.sys.parent / "uevent").read_text())["DEVNAME"]
        index = (part.sys / "partition").read_text().strip()
        run("efibootmgr", "--quiet", "--create-only", "--disk", "/dev/" + disk,
            "--part", index, "--label", "Wnix", "--loader", LOADER.replace("/", "\\"))
        order, _, entries = firmware()
        number = find_wnix()
        if not number:
            raise InstallError("Could not read back the Wnix firmware entry")
    if not entries[number][0]:
        run("efibootmgr", "--quiet", "--bootnum", number, "--active")
    if number not in order:
        if not order and (EFIVARS / "BootOrder-8be4df61-93ca-11d2-aa0d-00e098032b8c").exists():
            raise InstallError("Could not read the existing UEFI boot order")
        run("efibootmgr", "--quiet", "--bootorder", ",".join([*order, number]))
    print(f"UEFI firmware entry: Wnix (Boot{number})")


def grub_entry(label):
    safe_label(label)
    return (f"menuentry 'Wnix' --id xp-wnix {{\n"
            f"    search --no-floppy --label --set=root {label}\n"
            f"    chainloader {LOADER}\n"
            f"}}\n").encode()


def read_config(path):
    if path.resolve() != path or not path.is_file() or path.stat().st_size > 4 * 1024 * 1024:
        raise InstallError(f"Unsafe or missing GRUB configuration at {path}")
    return path.read_bytes()


def hook(config):
    return re.search(rb"""(?m)^\s*source\s+['"]?\$(?:\{config_directory\}|\{prefix\}|prefix)/custom\.cfg['"]?\s*$""",
                     config)


def contains_wnix(path, config, entry):
    if b"\n" + entry in b"\n" + config:
        return True
    if b"xp-wnix" in config or re.search(rb"""(?im)^\s*menuentry\s+['"]?Wnix['"]?\s""", config):
        raise InstallError(f"{path} already contains a different Wnix entry")
    return False


def add_custom(directory, entry):
    path = directory / "custom.cfg"
    config = read_config(directory / "grub.cfg")
    if contains_wnix(directory / "grub.cfg", config, entry):
        return
    if not hook(config):
        raise InstallError(f"{directory}/grub.cfg does not source custom.cfg")
    # Preserve the existing inode, permissions, labels and every prior menu item.
    if path.is_symlink() or (path.exists() and not path.is_file()):
        raise InstallError(f"Unsafe GRUB configuration at {path}")
    fd = os.open(path, os.O_RDWR | os.O_APPEND | os.O_CREAT | os.O_NOFOLLOW, 0o644)
    with os.fdopen(fd, "a+b") as custom:
        fcntl.flock(fd, fcntl.LOCK_EX)
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1 or info.st_size > 4 * 1024 * 1024:
            raise InstallError(f"Unsafe GRUB configuration at {path}")
        custom.seek(0)
        old = custom.read()
        if not contains_wnix(path, old, entry):
            addition = (b"\n" if old else b"") + entry
            try:
                if os.write(fd, addition) != len(addition):
                    raise InstallError(f"Incomplete write to {path}")
                os.fsync(fd)
            except (InstallError, OSError):
                os.ftruncate(fd, len(old))
                raise
    print(f"GRUB entry: {path}")


@contextmanager
def grub_directory(esp, vendor, current):
    config = vendor / "grub.cfg"
    if config.exists():
        data = read_config(config)
        if re.search(rb'(?im)^\s*source\s+["\x27]?(?:\(\$root\))?(?:/EFI|\$prefix/\.\.)/WnixOS/grub\.cfg["\x27]?\s*$', data):
            yield None  # This GRUB loads the entry published next to the Wnix EFI binary.
            return
        if hook(data):
            yield vendor
            return
        # Never mount another OS to edit its boot files. The ESP already holds
        # an independently sourceable entry, including on systems using stubs.
        print("GRUB uses an external configuration. To add Wnix, source /EFI/WnixOS/grub.cfg on this ESP.")
        yield None
        return
    # An embedded prefix can refer to the ESP, or the current system's /boot.
    roots = {esp}
    if current and esp in (Path("/boot/efi"), Path("/efi")):
        roots.add(Path("/boot"))
    dirs = [root / name for root in roots for name in ("grub", "grub2")
            if (root / name / "grub.cfg").is_file()]
    if len(dirs) != 1:
        raise InstallError("Could not identify the default GRUB configuration")
    yield dirs[0]


def register_menu(esp, part, order, current, entries):
    default = default_option(order, entries)
    _, uuid, file = entries.get(default, (False, "", ""))
    if not file:
        print("xp: No identifiable default EFI file. Choose Wnix in the firmware boot menu.", file=sys.stderr)
        return
    if uuid != part.partuuid:
        print("xp: Default boot manager uses a different ESP. Choose Wnix in the firmware boot menu.",
              file=sys.stderr)
        return
    if file == LOADER.lower() or file.endswith("/systemd-bootx64.efi"):
        return  # xp-boot already published the same-ESP loader/entries/wnix-os.conf.
    if not re.fullmatch(r"/efi/[a-z0-9][a-z0-9_.+-]*/(?:grub|shim)(?:x64)?\.efi", file):
        print(f"xp: No automatic menu integration for {file}. Choose Wnix in the firmware boot menu.",
              file=sys.stderr)
        return
    vendor = esp / "EFI" / Path(file).parent.name
    entry = grub_entry(probe(part.path)["LABEL"])
    try:
        with grub_directory(esp, vendor, current == default) as directory:
            if directory is not None:
                add_custom(directory, entry)
    except (OSError, InstallError, subprocess.CalledProcessError):
        print("xp: GRUB registration needs attention. Add this to the default GRUB custom.cfg:",
              entry.decode(), sep="\n", file=sys.stderr)
        raise


def main(esp, device):
    part = Partition.read(device)
    if part.gpt_type != ESP_TYPE:
        raise InstallError(f"{device} is not a GPT EFI System Partition")
    # Serialize firmware updates even when two installs use different ESPs.
    lock = os.open(EFIVARS, os.O_RDONLY)
    fcntl.flock(lock, fcntl.LOCK_EX)
    order, current, entries = firmware()
    try:
        register(part, order, entries)
    finally:
        register_menu(esp, part, order, current, entries)


if __name__ == "__main__":
    try:
        main(Path(sys.argv[1]), sys.argv[2])
    except (InstallError, OSError, subprocess.CalledProcessError, KeyError) as error:
        sys.exit(f"xp: {error}")
