import contextlib
import io
import os
import runpy
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "libexec"))
from xp_mounts import data_mounts, selected_mounts
from xp_storage import (
    ESP_TYPE, InstallError, Partition, boot_label, check_boot_directory, check_desktop,
    holds_installer, image_partitions, live_disks, require_esp_space,
)

DESKTOP = "/home/jason/Desktop"
FIRST = "PARTLABEL=Desktop"
SECOND = "LABEL=Storage"


class DataMounts(unittest.TestCase):
    def test_named_by_label_independent_of_order_and_location(self):
        first, second = data_mounts([(FIRST, DESKTOP), (SECOND, "/media/ιχ Archive")])
        self.assertEqual(first.path, DESKTOP)
        self.assertEqual(first.name, "ix-data-Desktop")
        self.assertEqual(second.fstab_path, r"/media/ιχ\040Archive")
        moved, = data_mounts([(SECOND, "/storage")])
        self.assertEqual(moved.name, second.name)

    def test_invalid_targets(self):
        for path in ("", "/", "home", "/home/../etc", "/home//user", "//home", "/root",
                     "/pkg/arch", "/sys/block", "/boot/EFI", "/dev", "/etc", "/init", "/usr/bin",
                     "/path\tinjection", "/a\nb", r"/foo\040bar", "/#comment"):
            with self.subTest(path=path), self.assertRaises(InstallError):
                data_mounts([(FIRST, path)])

    def test_desktop_protects_system_and_login(self):
        for path in ("/ix", "/home", "/home/jason", "/efi", "/lib64", "/var/log", "/sbin",
                     "/opt", "/srv", "/root/files"):
            with self.subTest(path=path), self.assertRaises(InstallError):
                data_mounts([(FIRST, path)], desktop_user="jason")
        self.assertEqual(data_mounts([(FIRST, DESKTOP)], desktop_user="jason")[0].path, DESKTOP)

    def test_no_nested_or_duplicate_mounts(self):
        for path in (DESKTOP, "/home", DESKTOP + "/nested"):
            with self.subTest(path=path), self.assertRaises(InstallError):
                data_mounts([(FIRST, DESKTOP), (SECOND, path)])
        with self.assertRaises(InstallError):
            data_mounts([(FIRST, DESKTOP), (FIRST, "/archive")])
        with self.assertRaises(InstallError):
            data_mounts([(FIRST, DESKTOP)], root_luks=FIRST)
        with self.assertRaises(InstallError):
            data_mounts([("invalid", DESKTOP)])

    @patch("xp_mounts.boot_label", return_value=FIRST)
    @patch("xp_mounts.probe")
    @patch.object(Partition, "read")
    def test_select_only_luks_data_partitions(self, read, probe, label):
        root = SimpleNamespace(path="/dev/vda2", rdev=2, gpt_type="linux")
        esp = SimpleNamespace(path="/dev/vda1", rdev=1, gpt_type=ESP_TYPE)
        device = "/dev/vda3"
        pairs = [(device, DESKTOP)]
        read.return_value = SimpleNamespace(path=device, rdev=3, gpt_type="linux")
        probe.side_effect = {device: {"TYPE": "crypto_LUKS", "UUID": FIRST},
                             root.path: {"TYPE": "ext4", "UUID": SECOND}}.__getitem__
        self.assertEqual(selected_mounts(pairs, root, esp), data_mounts([(FIRST, DESKTOP)]))
        probe.side_effect = None
        probe.return_value = {"TYPE": "ext4", "UUID": SECOND}
        with self.assertRaises(InstallError):
            selected_mounts(pairs, root, esp)
        for selected in (root, esp):
            read.return_value = selected
            with self.assertRaisesRegex(InstallError, "separate"):
                selected_mounts(pairs, root, esp)


class InstallerWorkspace(unittest.TestCase):
    @patch("xp_storage.cinnamon_metadata", return_value={"reserved": ["admin"], "esp_bytes": 60 << 20})
    def test_cinnamon_needs_account_pipe_and_efi_capacity(self, metadata):
        with tempfile.TemporaryDirectory() as scratch:
            source = Path(scratch)
            preferences = source / "etc/wnix/preferences"
            self.assertEqual(check_desktop(source, None, None), 0)
            preferences.parent.mkdir(parents=True)
            preferences.write_text("desktop=cinnamon\n")
            for name in ("boot/linux", "lib/ix/BOOTX64.EFI", "lib/ix/crypt-initrd"):
                (source / name).parent.mkdir(parents=True, exist_ok=True)
                (source / name).write_bytes(b"payload")
            read, write = os.pipe()
            with os.fdopen(read, "rb"), os.fdopen(write, "wb"):
                for name, fd in [(None, None), ("admin", read), ("root", read), ("user", 0)]:
                    with self.assertRaises(InstallError):
                        check_desktop(source, name, fd)
                required = check_desktop(source, "guest", read)
                self.assertGreater(required, 64 << 20)
                with self.assertRaisesRegex(InstallError, "EFI space"):
                    require_esp_space(64 << 20, required)
                require_esp_space(128 << 20, required)

    @patch("xp_storage.kernel_args", return_value={"img_loop": "/wnix.iso",
           "img_dev": "/dev/mapper/wnix_iso", "cryptdevice": "PARTLABEL=Desktop:wnix_iso"})
    @patch("xp_storage.block")
    def test_loop_source_excluded_after_cryptsetup_close(self, block, args):
        with tempfile.TemporaryDirectory() as work:
            desktop = Path(work) / "nvme0n1p3"
            desktop.mkdir()
            block.side_effect = [FileNotFoundError(), (Path("/dev/nvme0n1p3"), desktop, 3)]
            self.assertEqual(image_partitions(), {desktop})
            self.assertTrue(holds_installer({"PART_ENTRY_NAME": "Desktop"}))
            self.assertFalse(holds_installer({"PART_ENTRY_NAME": "ix"}))
            block.assert_called_with("/dev/disk/by-partlabel/Desktop")

    @patch("xp_storage.probe")
    def test_require_unique_labels(self, probe):
        with tempfile.TemporaryDirectory() as work:
            other = Path(work) / "other"
            other.mkdir()
            (other / "partition").touch()
            with (patch.object(Path, "iterdir", return_value=[other]),
                  patch.object(Path, "is_block_device", return_value=True),
                  patch.object(Path, "samefile", return_value=False)):
                selected = {"PART_ENTRY_NAME": "WnixOS", "LABEL": "EFI"}
                probe.side_effect = [selected, {}, selected, {}, selected, selected, selected, selected]
                self.assertEqual(boot_label("/dev/root"), "PARTLABEL=WnixOS")
                self.assertEqual(boot_label("/dev/esp", esp=True), "LABEL=EFI")
                for esp in (False, True):
                    with self.assertRaisesRegex(InstallError, "Duplicate label"):
                        boot_label("/dev/selected", esp=esp)


    @patch("xp_storage.mounts")
    def test_exclude_entire_live_usb_even_when_mounted_by_partition(self, mounts):
        with tempfile.TemporaryDirectory() as scratch:
            disk = Path(scratch)
            part = disk / "sda3"
            part.mkdir()
            (part / "partition").write_text("3")
            mounts.return_value = [SimpleNamespace(device=str(part), fstype="hfsplus",
                                                    path=Path("/run/live/medium"))]
            self.assertEqual(live_disks(), {disk})

    def test_preserve_existing_ix_and_legacy_wnix(self):
        with tempfile.TemporaryDirectory() as scratch:
            esp = Path(scratch)
            for name in ("ix", "wnix", "nixos", "GRUB", "limine"):
                (esp / "EFI" / name).mkdir(parents=True)
            check_boot_directory(esp)
            (esp / "EFI" / "WNIXos").mkdir()
            with self.assertRaises(InstallError):
                check_boot_directory(esp)

    def test_conflicting_menu_entry_stops_install_before_format(self):
        with tempfile.TemporaryDirectory() as scratch:
            esp = Path(scratch)
            entry = esp / "loader/entries/wnix-os.conf"
            entry.parent.mkdir(parents=True)
            entry.write_text("title Another operating system\n")
            with self.assertRaises(InstallError):
                check_boot_directory(esp)
            self.assertEqual(entry.read_text(), "title Another operating system\n")

    def test_never_recurses_into_a_busy_mount_point(self):
        workspace = runpy.run_path(str(REPO / "bin/xp-tui"))["workspace"]
        with tempfile.TemporaryDirectory() as scratch, patch.object(tempfile, "tempdir", scratch):
            with workspace() as work:
                (work / "crypt-initrd").touch()
            self.assertFalse(work.exists())
            with contextlib.redirect_stderr(io.StringIO()), workspace() as work:
                other_loader = work / "esp" / "other.efi"
                other_loader.write_text("preserve")
            self.assertEqual(other_loader.read_text(), "preserve")


if __name__ == "__main__":
    unittest.main()
