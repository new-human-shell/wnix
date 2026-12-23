"""Run with python3 -B -m unittest discover -s live. No block devices are opened."""
import contextlib
import io
import json
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "vendor/xp/libexec"))
app = runpy.run_path(str(HERE / "wnix-install"))
Disk, Error = app["Disk"], app["InstallError"]
globals_ = app["guided"].__globals__


class Menu(unittest.TestCase):
    def test_default_and_deferred_choices(self):
        cases = [
            (["", "", "2"], "desktop=tty\nmanager=nix\n"),
            (["9", "2", "2", "2"], "desktop=hyprland\nmanager=pacman\n"),
            (["3", "3", "2"], "desktop=cinnamon\nmanager=emerge\n"),
        ]
        for answers, expected in cases:
            with self.subTest(expected=expected), tempfile.TemporaryDirectory() as tmp:
                source = Path(tmp)
                (source / "etc/wnix").mkdir(parents=True)
                with (patch.dict(globals_, SOURCE=source, LOCK=source / "lock"), patch("builtins.input", side_effect=answers),
                      contextlib.redirect_stdout(io.StringIO()),
                      patch.dict(globals_, check_source=lambda _: None, run=lambda *args: None)):
                    app["configure"]()
                    self.assertEqual((source / "etc/wnix/preferences").read_text(), expected)

    def test_wifi_returns_to_choice(self):
        with (patch("builtins.input", side_effect=["wifi", "2"]),
              patch("subprocess.run") as command, contextlib.redirect_stdout(io.StringIO())):
            self.assertEqual(app["choose"]("Menu", [("a", "first"), ("b", "second")]), "b")
            command.assert_called_once_with(["nmtui-connect"])

    def test_guided_cancel(self):
        with (patch("builtins.input", return_value=""), contextlib.redirect_stdout(io.StringIO())):
            self.assertIsNone(app["choose"]("Disk number", [("disk", "/dev/vda")]))


class Guided(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.node = self.base / "sys"
        self.node.mkdir()
        self.path = self.base / "vda"
        self.size = 4 * 1024**3
        with self.path.open("xb") as image:
            image.truncate(self.size)
        (self.node / "ro").write_text("0")
        (self.node / "diskseq").write_text("8")
        (self.node / "size").write_text(str(self.size // 512))
        self.enterContext(patch.dict(
            globals_, block=lambda path: (path, self.node, 0), live_disks=set,
            require_inactive=lambda *args: None, probe=lambda path: {}, run=lambda *args, **kw: "",
        ))

    def test_refuse_unsafe_disks(self):
        self.assertEqual(Disk.blank(self.path).size, self.size)
        for reason in (
            dict(live_disks=lambda: {self.node}),
            dict(run=lambda *args, **kw: "crypto_LUKS"),
            dict(probe=lambda path: {"TYPE": "swap"}),
        ):
            with patch.dict(globals_, **reason), self.assertRaises(Error):
                Disk.blank(self.path)
        for name, value in [("ro", "1"), ("size", "3"), ("vda1/partition", "1")]:
            entry = self.node / name
            old = entry.read_text() if entry.exists() else None
            entry.parent.mkdir(exist_ok=True)
            entry.write_text(value)
            with self.assertRaises(Error):
                Disk.blank(self.path)
            if old is None:
                entry.unlink()
            else:
                entry.write_text(old)
        with self.path.open("r+b") as image:
            image.seek(self.size - 1)
            image.write(b"x")
        with self.assertRaises(Error):
            Disk.blank(self.path)

    def test_recheck_after_confirmation(self):
        disk = Disk.blank(self.path)
        (self.node / "diskseq").write_text("9")
        with patch("subprocess.run") as command, self.assertRaises(Error):
            disk.partition()
        command.assert_not_called()

    @unittest.skipUnless(shutil.which("sfdisk"), "requires util-linux")
    def test_layout_on_regular_file(self):
        disk = Disk.blank(self.path)
        # No kernel partitions exist for our regular file. Check the actual
        # partition table sfdisk wrote before the expected lookup failure.
        with patch.object(app["Partition"], "read", side_effect=FileNotFoundError), \
                self.assertRaises(FileNotFoundError):
            disk.partition()
        table = json.loads(subprocess.check_output(["sfdisk", "-J", self.path]))["partitiontable"]
        self.assertEqual(table["label"], "gpt")
        esp, root = table["partitions"]
        self.assertEqual(esp["size"] * table["sectorsize"], 512 * 1024**2)
        self.assertEqual(esp["type"].lower(), "c12a7328-f81f-11d2-ba4b-00a0c93ec93b")
        self.assertEqual(root["type"].lower(), "0fc63daf-8483-4772-8e79-3d69d8477de4")


if __name__ == "__main__":
    unittest.main()
