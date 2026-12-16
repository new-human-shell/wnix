"""Record the running system's disks before Calamares scans them."""

import json
import os
import re
import subprocess


def inventory(devices):
    nodes = {}

    def visit(node):
        children = node.get("children", [])
        # A mapper or other holder reserves its whole backing device, even
        # when unmounted. A mounted partition only reserves its own space.
        held = any(child["type"] != "part" for child in children)
        busy = held or node["ro"] or any(node["mountpoints"])
        entry = {
            "busy": busy,
            "id": [node["disk-seq"], node["maj:min"], node["start"], node["size"]],
        }
        if node["type"] == "disk":
            entry["canPartition"] = not busy
        nodes[node["path"]] = entry
        for child in children:
            if child["type"] == "part" and visit(child):
                entry["busy"] = True
        return entry["busy"]

    for disk in devices:
        if disk["type"] == "disk" and disk["size"] > 0:
            visit(disk)
    return nodes


def scan():
    output = subprocess.check_output([
        "lsblk", "--json", "--tree", "--bytes", "--paths",
        "--output", "PATH,TYPE,DISK-SEQ,MAJ:MIN,START,SIZE,RO,MOUNTPOINTS",
    ])
    return inventory(json.loads(output)["blockdevices"])


def verify():
    original = os.environ.get("WNIX_HOST_STORAGE")
    if original is not None and json.loads(original) != scan():
        raise RuntimeError("Disks or mounts changed. Restart the installer and review the partitions.")


def target_swap(hardware, partitions):
    """nixos-generate-config sees all active swap even with --root."""
    if "WNIX_HOST_STORAGE" not in os.environ:
        return hardware
    claimed = set()
    for part in partitions:
        if part["claimed"] and part["fs"] == "linuxswap":
            mapper = part.get("luksMapperName")
            device = f"/dev/mapper/{mapper}" if mapper else part["device"]
            claimed.add(os.path.realpath(device))

    def keep_claimed(match):
        entries = re.findall(r'\{ device = "([^"]+)"; \}', match[1])
        selected = [f'{{ device = "{path}"; }}' for path in entries if os.path.realpath(path) in claimed]
        return "  swapDevices = [ " + " ".join(selected) + " ];"

    return re.sub(r"^  swapDevices =\s*\[([^]]*)\];", keep_claimed, hardware, flags=re.MULTILINE)


if __name__ == "__main__":
    print(json.dumps(scan(), separators=(",", ":")))
