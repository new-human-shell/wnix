import runpy
import os
import shlex
import subprocess
import tempfile
import unittest
from pathlib import Path

configure = runpy.run_path(str(Path(__file__).with_name("wnix-cinnamon-boot")))["configure"]


class FirstBoot(unittest.TestCase):
    def test_only_empty_interrupted_keyring_locks_are_stale(self):
        service = Path(__file__).resolve().parents[1] / "tools/cinnamon/first-boot-keyring.service"
        startup = next(line.removeprefix("ExecStartPre=") for line in service.read_text().splitlines()
                       if line.startswith("ExecStartPre="))
        with tempfile.TemporaryDirectory() as tmp:
            lock = Path(tmp) / "gnupg/pubring.gpg.lock"
            lock.parent.mkdir()
            other = lock.with_name(".#lk-test")
            boot = Path(tmp) / "boot"
            boot.touch()
            os.utime(boot, (100, 100))
            cmd = [arg.replace("/etc/pacman.d", tmp).replace("/proc/1", str(boot))
                   for arg in shlex.split(startup)]
            for content, mtime, remove in [(b"", 50, True), (b"", 150, False), (b"owner", 50, False)]:
                with self.subTest(content=content, mtime=mtime):
                    lock.write_bytes(content)
                    other.hardlink_to(lock)
                    os.utime(lock, (mtime, mtime))
                    subprocess.run(cmd, check=True)
                    self.assertEqual(lock.exists(), not remove)
                    self.assertEqual(other.read_bytes(), content)
                    lock.unlink(missing_ok=True)
                    other.unlink()


class DesktopBoot(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.boot = self.root / "esp"
        self.desktop = self.root / "pkg/arch"
        for path in (self.root / "etc", self.boot, self.desktop / "etc", self.desktop / "boot"):
            path.mkdir(parents=True)
        for name in ("vmlinuz-linux", "wnix-desktop.img"):
            (self.desktop / "boot" / name).write_text(name)
        self.config = self.boot / "limine.conf"
        self.config.write_text("serial: yes\ntimeout: 5\n/Wnix\n  protocol: linux\n/Wnix (serial)\n")
        self.fstab = self.root / "etc/fstab"
        self.esp = "LABEL=EFI /boot vfat noauto,umask=0077 0 0\n"

    def test_encrypted(self):
        data = "/dev/mapper/ix-data-Data /home/me/Desktop auto nodev,nosuid 0 0\n"
        self.fstab.write_text("/dev/mapper/ix-root / btrfs defaults,subvolid=5 0 0\n" + self.esp + data)
        extra = "ix-data-Data PARTLABEL=Data none luks\n"
        (self.root / "etc/crypttab").write_text("ix-root PARTLABEL=ix none luks\n" + extra)
        configure(self.root, self.boot)
        config = self.config.read_text()
        self.assertIn("cryptdevice=PARTLABEL=ix:ix-root root=/dev/mapper/ix-root", config)
        self.assertIn("rootflags=subvolid=5", config)
        self.assertLess(config.index("/Wnix (Cinnamon)"), config.index("/Wnix (console recovery"))
        self.assertIn("/Wnix (serial)", config)
        self.assertEqual((self.desktop / "etc/crypttab").read_text(), extra)
        table = (self.desktop / "etc/fstab").read_text()
        self.assertIn("LABEL=EFI /efi vfat noauto", table)
        self.assertIn(data, table)
        self.assertNotIn("UUID", table + config)
        self.assertEqual((self.boot / "desktop-linux").read_text(), "vmlinuz-linux")
        self.assertEqual((self.boot / "desktop-initrd").read_text(), "wnix-desktop.img")

    def test_plain(self):
        self.fstab.write_text("LABEL=wnix / ext4 defaults 0 0\n" + self.esp)
        configure(self.root, self.boot)
        self.assertIn("root=LABEL=wnix rootfstype=ext4 rw", self.config.read_text())
        self.assertIn("disablehooks=encrypt", self.config.read_text())
        self.assertNotIn("cryptdevice", self.config.read_text())

    def test_reject_unexpected_device(self):
        self.fstab.write_text("/dev/sda2 / ext4 defaults 0 0\n" + self.esp)
        with self.assertRaises(ValueError):
            configure(self.root, self.boot)
        self.assertFalse((self.boot / "desktop-linux").exists())
