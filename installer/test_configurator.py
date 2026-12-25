"""Exercise the destructive boundary without opening a block device."""
from contextlib import redirect_stdout
import io
from pathlib import Path
import unittest
from unittest.mock import patch

import configurator as ui


DISK = {
    "path": "/dev/vda", "size": 64 * ui.GIB, "type": "disk", "ro": False,
    "pttype": None, "fstype": None, "mountpoints": [None], "sequence": "9",
    "model": "Test disk", "serial": "A",
}


class Configurator(unittest.TestCase):
    def test_only_blank_whole_disks(self):
        self.assertTrue(ui.blank(DISK))
        for change in [
            dict(type="part"), dict(ro=True), dict(size=ui.MIN_DISK - 1),
            dict(pttype="gpt"), dict(fstype="iso9660"), dict(mountpoints=["/"]),
            dict(children=[{"type": "crypt"}]),
        ]:
            with self.subTest(change=change):
                self.assertFalse(ui.blank(DISK | change))

    @patch.object(ui, "run")
    def test_residual_signatures_rule_out_apparently_empty_disk(self, run):
        run.return_value = "linux_raid_member\n"
        with patch.object(ui, "inventory", return_value=[DISK]):
            self.assertEqual(ui.candidates(), {})
        run.assert_called_once_with("wipefs", "--no-act", "--noheadings", "--output",
                                    "TYPE", "/dev/vda", capture=True)

    @patch.object(ui, "run")
    @patch.object(Path, "exists", return_value=True)
    @patch.object(ui.os.path, "lexists", return_value=False)
    def test_reject_disk_swap_before_partitioning(self, _, __, run):
        replacement = DISK | {"sequence": "10"}
        with patch.object(ui, "candidates", return_value={"/dev/vda": replacement}):
            with self.assertRaisesRegex(ui.InstallError, "disk changed"):
                ui.partition(DISK)
        run.assert_not_called()

    @patch.object(ui, "run")
    @patch.object(Path, "exists", return_value=True)
    @patch.object(ui.os.path, "lexists", return_value=True)
    def test_duplicate_labels_never_accepted(self, _, __, run):
        with self.assertRaisesRegex(ui.InstallError, "Already present"):
            ui.partition(DISK)
        run.assert_not_called()

    def test_capacity_computed_from_store_paths(self):
        with patch.object(ui, "run", return_value=f"/a {23 * ui.GIB}\n/b {11 * ui.GIB}\n"):
            self.assertEqual(ui.requirement("system"), (39 * ui.GIB, 2))

    @patch.object(ui, "requirement", return_value=(ui.MIN_DISK, 20))
    def test_full_device_name_must_be_typed_twice(self, _):
        for confirmation in ("", "yes", "/dev/vda", "erase /dev/vdb", "erase /dev/vda"):
            with self.subTest(confirmation=confirmation), redirect_stdout(io.StringIO()), \
                 patch.object(ui, "candidates", return_value={"/dev/vda": DISK}), \
                 patch.object(ui, "deploy") as deploy, patch.object(ui, "check_target"), \
                 patch.object(ui, "ask_password", return_value="not-a-real-password"), \
                 patch("builtins.input", side_effect=["/dev/vda", confirmation, "n"]):
                ui.install("system", "source")
                self.assertEqual(deploy.called, confirmation == "erase /dev/vda")

    def test_gpt_names_match_the_boot_module(self):
        target = (Path(__file__).resolve().parents[1] / "nix/disk.nix").read_text()
        for line in ui.LAYOUT.splitlines():
            if "name=" in line:
                label = line.split("name=")[1]
                self.assertIn(f'/dev/disk/by-partlabel/{label}"', target)
        self.assertIn(ui.ROOT, target)


if __name__ == "__main__":
    unittest.main()
