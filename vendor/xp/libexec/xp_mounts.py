"""Existing LUKS data volumes are identified by their headers, never reformatted."""
from dataclasses import dataclass
import os
from pathlib import Path

from xp_storage import ESP_TYPE, InstallError, Partition, probe, safe_label, boot_label


@dataclass(frozen=True)
class DataMount:
    spec: str
    path: str

    @property
    def name(self):
        return f"ix-data-{self.spec.split('=')[1]}"

    @property
    def fstab_path(self):
        return self.path.replace(" ", r"\040")


def data_mounts(pairs, root_luks="", *, desktop_user=None):
    """Validate the same label/path pairs at selection and at deployment."""
    result = []
    used = {root_luks}
    targets = set()
    # Keep the payload, boot files and early system mounts visible.
    reserved = {"bin", "boot", "dev", "etc", "include", "init", "lib", "lost+found",
                "nix", "pkg", "proc", "run", "src", "sys", "tmp", "usr"}
    if desktop_user:
        reserved.update({"ix", "efi", "var", "sbin", "lib64", "opt", "srv", "root"})
    for spec, path in pairs:
        if desktop_user and path in {"/home", f"/home/{desktop_user}"}:
            raise InstallError(f"{path} would hide the desktop login. Choose a subdirectory.")
        key, _, label = spec.partition("=")
        if key not in {"LABEL", "PARTLABEL"} or not label:
            raise InstallError("Data devices need a partition name or volume label")
        safe_label(label)
        if spec in used or any(v.name == "ix-data-" + label for v in result):
            raise InstallError(f"LUKS label {label} is already selected")
        target = Path(path)
        if (target.anchor != "/" or str(target) != path or ".." in target.parts
                or not path.isprintable() or "\\" in path or "#" in path
                or any(len(os.fsencode(part)) > 255 for part in target.parts)):
            raise InstallError(f"Choose an absolute data path without escapes or traversal: {path!r}")
        if len(target.parts) == 1 or target.parts[1] in reserved or path == "/root":
            raise InstallError(f"{path} would hide part of the installed system")
        if any(target.is_relative_to(other) or other.is_relative_to(target) for other in targets):
            raise InstallError(f"{path} overlaps another data mount")
        targets.add(target)
        used.add(spec)
        result.append(DataMount(spec, path))
    return result


def selected_mounts(pairs, root, esp, *, desktop_user=None):
    """Read only the raw LUKS headers, including those already in use on this host."""
    headers = []
    for device, path in pairs:
        part = Partition.read(device)
        if part.rdev in (root.rdev, esp.rdev) or part.gpt_type == ESP_TYPE:
            raise InstallError(f"Choose a data partition separate from root and EFI: {part.path}")
        tags = probe(part.path)
        if tags.get("TYPE") != "crypto_LUKS":
            raise InstallError(f"{part.path} is not an existing LUKS container")
        headers.append((boot_label(part.path), path))
    return data_mounts(headers, desktop_user=desktop_user)
