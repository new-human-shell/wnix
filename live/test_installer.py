"""Run with python3 -B -m unittest discover -s live. No block devices are opened."""
import contextlib
import io
import json
import os
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "vendor/xp/libexec"))
app = runpy.run_path(str(HERE / "wnix-install"))
Disk, Error = app["Disk"], app["InstallError"]
globals_ = app["guided"].__globals__


class Menu(unittest.TestCase):
    def test_default_and_desktop_choices(self):
        cases = [
            (["", "", "4"], "desktop=tty\nmanager=nix\n"),
            (["9", "2", "2", "4"], "desktop=cinnamon\nmanager=pacman\n"),
            (["2", "3", "4"], "desktop=cinnamon\nmanager=emerge\n"),
            (["2", "", "4"], "desktop=cinnamon\nmanager=nix\n"),
        ]
        for answers, expected in cases:
            with self.subTest(expected=expected), tempfile.TemporaryDirectory() as tmp:
                source = Path(tmp)
                (source / "etc/wnix").mkdir(parents=True)
                with (patch.dict(globals_, SOURCE=source, LOCK=source / "lock"), patch("builtins.input", side_effect=answers),
                      contextlib.redirect_stdout(io.StringIO()),
                      patch.object(Path, "is_file", return_value=True),
                      patch.dict(globals_, check_source=lambda _: None, launch_xp=Mock(),
                                 desktop_account=lambda: ("tester", b"example"))):
                    app["configure"]()
                    self.assertEqual((source / "etc/wnix/preferences").read_text(), expected)

    def test_ix_uses_its_own_installer_without_manager(self):
        with (patch("builtins.input", side_effect=["3"]) as prompt, patch("subprocess.run") as command,
              patch.object(Path, "is_file", return_value=True), contextlib.redirect_stdout(io.StringIO())):
            app["configure"]()
            self.assertEqual(prompt.call_count, 1)
            command.assert_called_once_with(["/usr/local/bin/ix-install"], check=True)

    def test_login_retries_and_passes_hash_only_over_pipe(self):
        def child(command, pass_fds, check):
            self.assertTrue(check)
            self.assertNotIn("example-password", " ".join(command))
            self.assertNotIn("$6$", " ".join(command))
            self.assertTrue(os.read(pass_fds[0], 512).startswith(b"$6$"))

        output = io.StringIO()
        with (patch.dict(globals_, cinnamon_metadata=lambda: {"reserved": ["admin"]}),
              patch("builtins.input", side_effect=["admin", "root", "tester"]),
              patch("getpass.getpass", side_effect=["short", "wrong-entry", "mismatch",
                                                     "example-password", "example-password"]),
              contextlib.redirect_stdout(output)):
            account = app["desktop_account"]()
            self.assertEqual(account[0], "tester")
            with patch("subprocess.run", side_effect=child):
                app["launch_xp"](account=account)
        self.assertNotIn("example-password", output.getvalue())
        self.assertNotIn("$6$", output.getvalue())

    def test_cancel_login_before_storage_and_no_fallback_echo(self):
        with (patch.dict(globals_, cinnamon_metadata=lambda: {"reserved": []}),
              patch("builtins.input", side_effect=["tester", "tester"]),
              patch("getpass.getpass", side_effect=["", app["getpass"].GetPassWarning()]),
              contextlib.redirect_stdout(io.StringIO())):
            self.assertIsNone(app["desktop_account"]())
            with self.assertRaisesRegex(Error, "Cannot hide"):
                app["desktop_account"]()

    def test_wifi_returns_to_choice(self):
        with (patch("builtins.input", side_effect=["wifi", "2"]),
              patch("subprocess.run") as command, contextlib.redirect_stdout(io.StringIO())):
            self.assertEqual(app["choose"]("Menu", [("a", "first"), ("b", "second")]), "b")
            command.assert_called_once_with(["nmtui-connect"])

    def test_guided_cancel(self):
        with (patch("builtins.input", return_value=""), contextlib.redirect_stdout(io.StringIO())):
            self.assertIsNone(app["choose"]("Disk number", [("disk", "/dev/vda")]))


class ExistingPartition(unittest.TestCase):
    def test_never_formats_recognized_filesystems_or_esp(self):
        for kind, mode in (("crypto_LUKS", "luks-keep"), ("btrfs", "keep"), ("ext4", "keep")):
            root, esp = Mock(path="/dev/vda4", partuuid="root"), Mock(path="/dev/vda1", partuuid="efi")
            options = ([((root, kind), "Linux")], [(esp, "EFI")])
            run = Mock()
            with (self.subTest(kind=kind), patch.dict(globals_, partitions=lambda: options, run=run),
                  patch("builtins.input", side_effect=["1", ""]), contextlib.redirect_stdout(io.StringIO())):
                app["existing"]()
                root.confirm_identity.assert_called_once_with()
                esp.confirm_identity.assert_called_once_with()
                self.assertIn(mode, run.call_args.args)
                self.assertNotIn("--format-esp", run.call_args.args)

    def test_cancel_at_root_does_nothing(self):
        run = Mock()
        with (patch.dict(globals_, partitions=lambda: ([((Mock(), "btrfs"), "Root")], [(Mock(), "EFI")]),
                         run=run), patch("builtins.input", return_value=""),
              contextlib.redirect_stdout(io.StringIO())):
            app["existing"]()
        run.assert_not_called()

    def test_does_not_close_other_mappings(self):
        run = Mock()
        with patch.dict(globals_, kernel_args=lambda: {"img_dev": "/dev/mapper/other", "copytoram": "y"},
                        run=run):
            app["release_iso"]()
        run.assert_not_called()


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

    def test_label_selection_is_scoped_to_original_disk(self):
        disk = Disk.blank(self.path)
        esp = Mock(sys=self.node / "vda1", diskseq=disk.sequence, path=Path("/dev/vda1"),
                   gpt_type=app["ESP_TYPE"])
        root = Mock(sys=self.node / "vda2", diskseq=disk.sequence, path=Path("/dev/vda2"),
                    gpt_type=app["LINUX_FILESYSTEM"])
        for number, part in (("2", root), ("1", esp)):
            part.sys.mkdir()
            (part.sys / "partition").write_text(number)
        labels = {root.path: "WnixOS", esp.path: "WNIXEFI"}
        with (patch.object(app["Partition"], "read", side_effect={esp.path: esp, root.path: root}.__getitem__),
              patch.dict(globals_, probe=lambda p: {"PART_ENTRY_NAME": labels[p]},
                         boot_label=lambda p: "PARTLABEL=" + labels[p])):
            self.assertEqual(disk.discover_partitions(), ("/dev/vda1", "/dev/vda2"))
            root.diskseq = "updated"
            with self.assertRaises(Error):
                disk.discover_partitions()
            root.diskseq = disk.sequence
            labels[root.path] = "WNIXEFI"
            with self.assertRaises(Error):
                disk.discover_partitions()

    @unittest.skipUnless(shutil.which("sfdisk"), "requires util-linux")
    def test_layout_on_regular_file(self):
        disk = Disk.blank(self.path)
        # No kernel partitions exist for our regular file. Check the actual
        # partition table sfdisk wrote before the expected lookup failure.
        with self.assertRaisesRegex(Error, "both new partitions"):
            disk.partition()
        table = json.loads(subprocess.check_output(["sfdisk", "-J", self.path]))["partitiontable"]
        self.assertEqual(table["label"], "gpt")
        esp, root = table["partitions"]
        self.assertEqual((esp["name"], root["name"]), ("WNIXEFI", "WnixOS"))
        self.assertEqual(esp["size"] * table["sectorsize"], 512 * 1024**2)
        self.assertEqual(esp["type"].lower(), "c12a7328-f81f-11d2-ba4b-00a0c93ec93b")
        self.assertEqual(root["type"].lower(), "0fc63daf-8483-4772-8e79-3d69d8477de4")


if __name__ == "__main__":
    unittest.main()
