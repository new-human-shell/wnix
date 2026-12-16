"""Keep the changes to the stock NixOS Calamares job explicit."""

from pathlib import Path
import re
import sys


def substitute(path, replacements):
    text = path.read_text(encoding="utf-8")
    for before, after in replacements:
        if text.count(before) != 1:
            raise ValueError(f"Ark expected one {before!r} in {path.name}")
        text = text.replace(before, after)
    path.write_text(text, encoding="utf-8")


out = Path(sys.argv[1])
settings = out / "etc/calamares/settings.conf"
branding = out / "share/calamares/branding/nixos/branding.desc"
slideshow = branding.with_name("show.qml")
module = out / "lib/calamares/modules/nixos/main.py"

substitute(settings, [
    ("instances:\n", """instances:
- id:       repository
  module:   notesqml
  config:   repository.conf
- id:       preflight
  module:   nixos
  config:   preflight.conf
- id:       checkout
  module:   nixos
  config:   checkout.conf
"""),
    ("  - notesqml@unfree\n", "  - notesqml@unfree\n  - notesqml@repository\n"),
    ("- exec:\n", "- exec:\n  - nixos@preflight\n"),
    ("  - umount\n", "  - nixos@checkout\n  - umount\n"),
])

# Brand the installer while preserving localization, including stock translated
# strings that use the product name from the branding component.
substitute(branding, [
    ('    productIcon:         "nixos-logomark-default-flat-none.svg"',
     '    productIcon:         "wnix-installer.svg"'),
])
text = branding.read_text(encoding="utf-8")
text = re.sub(
    r"^(\s*(?:productName|shortProductName|versionedName|shortVersionedName|bootloaderEntryName))\s*:.*$",
    r"\1: wnix", text, flags=re.MULTILINE,
)
text = text.replace('"nixos-logomark-default-flat-none.svg"', '"ark.png"')
text = text.replace('"white.png"', '"ark.png"')
branding.write_text(text, encoding="utf-8")

substitute(slideshow, [
    ('"gfx-landing-reproducible.png"', '"ark.png"'),
    ('"gfx-landing-reliable.png"', '"ark.png"'),
])

substitute(module, [
    ("import re\n", """import re
import sys
from pathlib import Path

sys.path.insert(0, "@support@")
import ark_support as ark
import host_storage
"""),
    ("      ./hardware-configuration.nix\n", "      ./hardware-configuration.nix\n      ./ark/ark-system.nix\n"),
    ("""  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
""", """  # Keep Wnix's boot files on the ESP in separate directories.
  boot.loader = (import ./ark/efi-boot.nix { }).boot.loader;
"""),
    ("def run():", "def install(repository):"),
    ('    config = os.path.join(root_mount_point, "etc/nixos/configuration.nix")',
     '''    root = Path(root_mount_point).resolve(strict=True)
    if root == Path("/") or not os.path.ismount(root):
        raise RuntimeError("Calamares did not mount the target system.")
    ark.check_destination(root, repository)
    ark.install_source(root)
    config = os.path.join(root_mount_point, "etc/nixos/configuration.nix")'''),
    ('catenate(variables, "hostname", "nixos")', 'catenate(variables, "hostname", "wnix")'),
    ('version = ".".join(subprocess.getoutput(["nixos-version"]).split(".")[:2])[:5]',
     'version = "@release@"'),
    ('["pkexec", "nixos-generate-config", "--root", root_mount_point]',
     '["nixos-generate-config", "--root", root_mount_point, "--dir", "/etc/nixos"]'),
    ('    if htxt_fixed != htxt:',
     '''    htxt_fixed = host_storage.target_swap(htxt_fixed, gs.value("partitions"))
    if htxt_fixed != htxt:'''),
    ('"/run/current-system/sw/share/systemd/kbd-model-map"', '"@modelMap@"'),
    ('["pkexec", "loadkeys", gs.value("keyboardVConsoleKeymap").strip()]',
     '["loadkeys", "--parse", gs.value("keyboardVConsoleKeymap").strip()]'),
    ('["pkexec", "loadkeys", vconsole]', '["loadkeys", "--parse", vconsole]'),
    ('["pkexec", "chmod", "755", root_mount_point]', '["chmod", "755", root_mount_point]'),
    ('    nixosInstallCmd = [ "pkexec" ]',
     '    nixosInstallCmd = ["env", f"NIXOS_CONFIG={config}"]'),
    ('            "nixos-install",\n', '''            "nixos-install",
            "--no-channel-copy",
            "--file",
            "@nixpkgs@/nixos/default.nix",
            "-I",
            "nixpkgs=@nixpkgs@",
'''),
])

with module.open("a", encoding="utf-8") as file:
    file.write('''

def run():
    try:
        gs = libcalamares.globalstorage
        repository = ark.check_repository(
            gs.value("wnixRepositoryURL") or "", gs.value("wnixRepositoryPath") or "",
        )
        if libcalamares.job.configuration.get("preflight", False):
            ark.check_remote(repository)
            host_storage.verify()
            return None
        if libcalamares.job.configuration.get("checkout", False):
            root = Path(gs.value("rootMountPoint")).resolve(strict=True)
            if root == Path("/") or not os.path.ismount(root):
                raise RuntimeError("Calamares did not mount the target system.")
            ark.clone_repository(root, repository, gs.value("username"))
            return None
        return install(repository)
    except (OSError, RuntimeError, ValueError, subprocess.CalledProcessError) as error:
        return ("Wnix installation could not continue", str(error))
''')
