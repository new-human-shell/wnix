"""Stable names shared by the ix ISO wizard and xp's deployment step."""
import re
from pathlib import Path

from xp_storage import InstallError, probe


def label_for(path, *, esp=False, blank=False):
    tags = probe(path)
    field = "LABEL" if esp or not tags.get("PART_ENTRY_NAME") else "PART_ENTRY_NAME"
    label = tags.get(field) or ("ix" if blank else "")
    if not re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_.+-]{0,35}", label):
        kind = "a FAT label" if esp else "a GPT name or filesystem label"
        raise InstallError(f"Give {path} {kind} using letters, numbers, dots, underscores or hyphens.")
    for entry in Path("/sys/class/block").glob("*/partition"):
        other = Path("/dev") / entry.parent.name
        if not other.is_block_device() or other.samefile(path):
            continue
        if probe(other).get(field) == label:
            raise InstallError(f"{path} and {other} both use {field} {label}. Choose unique labels.")
    return ("PARTLABEL=" if field == "PART_ENTRY_NAME" else "LABEL=") + label


def grub_entry(esp):
    return ("menuentry 'ix' --id xp-ix {\n"
            f"    search --no-floppy --label --set=root '{esp.removeprefix('LABEL=')}'\n"
            "    chainloader /EFI/ix/ix.efi\n"
            "}\n")
