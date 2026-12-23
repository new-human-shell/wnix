#!/usr/bin/env python3
"""Boot the installer, select Wnix from an existing menu and read existing LUKS data.

Run tests/uefi.py [--grub] [ISO] with QEMU, pexpect and OVMF.
The VM gets a disposable disk and firmware variables, the ISO and a read-only EFI file.
"""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import pexpect


def firmware(key, *candidates):
    for path in [os.environ.get(key), *candidates]:
        if path and Path(path).is_file():
            return Path(path).resolve()
    sys.exit(f"Set {key} to the firmware file")


def vm(work, code, *extra):
    guest = pexpect.spawn("qemu-system-x86_64", [
        "-machine", "q35,accel=kvm:tcg", "-cpu", "host" if os.access("/dev/kvm", os.W_OK) else "max", "-m", "4096", "-smp", "2", "-nic", "none",
        "-no-reboot", "-display", "none", "-monitor", "none",
        "-chardev", "stdio,id=console,signal=off", "-serial", "chardev:console",
        "-drive", f"if=pflash,unit=0,format=raw,readonly=on,file={code}",
        "-drive", "if=pflash,unit=1,format=raw,file=vars.fd",
        "-drive", "if=virtio,format=raw,file=disk.raw", *extra,
    ], cwd=str(work), timeout=180, encoding="utf-8", codec_errors="replace")
    if os.environ.get("XP_VM_VERBOSE"):
        guest.logfile_read = sys.stdout
    return guest


def check(guest, command):
    guest.send(command + """; printf 'xp-test-%s\\n' "$?"\r""")
    guest.expect(r"xp-test-(\d+)\r")
    if guest.match[1] != "0":
        raise RuntimeError(guest.before + "\nGuest command failed: " + command)


def systemd_menu(guest):
    check(guest, "mkdir -p /mnt/EFI/systemd /mnt/loader/entries "
                 "&& dd if=/dev/vdb of=/mnt/EFI/systemd/systemd-bootx64.efi bs=512 skip=2048")
    check(guest, r"printf 'title Other OS\nefi /EFI/other.efi\n' > /mnt/loader/entries/other.conf")
    check(guest, "cp /opt/ix/lib/ix/BOOTX64.EFI /mnt/EFI/other.efi")
    check(guest, r"printf 'default other.conf\ntimeout 15\n' > /mnt/loader/loader.conf")
    check(guest, r"efibootmgr -c -d /dev/vda -p 1 -L 'Linux Boot Manager' "
                 r"-l '\EFI\systemd\systemd-bootx64.efi'")


def grub_menu(guest):
    check(guest, "mkdir -p /mnt/EFI/test && dd if=/dev/vdb of=/mnt/EFI/test/grubx64.efi bs=512 skip=2048")
    check(guest, r"""printf 'serial --unit=0 --speed=115200\nterminal_input serial\n"""
                 r"""terminal_output serial\nset timeout=15\nmenuentry "Other OS" { reboot; }\n"""
                 r"""if [ -f /EFI/WnixOS/grub.cfg ]; then\n    source /EFI/WnixOS/grub.cfg\nfi\n' > /mnt/EFI/test/grub.cfg""")
    check(guest, r"efibootmgr -c -d /dev/vda -p 1 -L GRUB -l '\EFI\test\grubx64.efi'")


def prepare_disk(guest, grub):
    check(guest, r"printf 'label: gpt\nsize=128M,type=U,name=EFI\nsize=3G,type=L,name=WnixOS\nsize=512M,type=L,name=Data\n'"
                 " | sfdisk --quiet /dev/vda")
    check(guest, "udevadm settle && mkfs.fat -F 32 -n EFI /dev/vda1 && mount /dev/vda1 /mnt")
    if grub:
        grub_menu(guest)
    else:
        systemd_menu(guest)
    check(guest, "cd /mnt && find . -type f -exec sha256sum {} + >/tmp/original "
                 "&& cd / && umount /mnt")
    check(guest, "efibootmgr | sed -n 's/^BootOrder: //p' >/tmp/order")

    check(guest, "printf secret >/tmp/key && cryptsetup luksFormat -q --type luks2 "
                 "--pbkdf pbkdf2 --iter-time 100 --key-file /tmp/key /dev/vda3")
    check(guest, "cryptsetup open --key-file /tmp/key /dev/vda3 existing "
                 "&& mkfs.btrfs -q /dev/mapper/existing")
    check(guest, "mount /dev/mapper/existing /mnt && echo retained > /mnt/sentinel "
                 "&& umount /mnt && cryptsetup close existing")
    check(guest, "sha256sum /dev/vda3 >/tmp/data")


def install(guest, grub):
    def answer(prompt, value):
        guest.expect_exact(prompt)
        guest.send(value + "\r")

    guest.expect_exact("Serial installer")
    # GRUB can drop input while it is drawing the rest of the menu.
    answer("automatically in", "\x1b[B")
    answer("Desktop [1]", "")
    answer("Package manager [1]", "")
    answer("Storage [1]", "shell")
    guest.expect_exact("# ")
    print("Preparing a GPT disk with existing LUKS data", flush=True)
    prepare_disk(guest, grub)
    guest.send("exit\r")

    print("Installing Wnix from the live TUI", flush=True)
    answer("Storage [1]", "4")
    answer("Root partition device", "/dev/vda2")
    answer("EFI System Partition device: ", "/dev/vda1")
    guest.expect(r"(\d+)\. Erase the partition and format it as ext4")
    answer("How should xp prepare the root partition? ", guest.match[1])
    answer("Keep the existing files on the EFI partition? ", "")
    answer("Existing LUKS data partition", "/dev/vda3")
    answer("Mount at ", "/home/jason/Desktop")
    answer("Existing LUKS data partition", "")
    answer("Type ERASE /dev/vda2 to install", "ERASE /dev/vda2")
    guest.expect_exact("Wnix installed.")
    answer("or type shell: ", "shell")
    guest.expect_exact("# ")

    print("Checking data, existing EFI files, menu entries and BootOrder", flush=True)
    check(guest, "sha256sum -c /tmp/data && mount /dev/vda1 /mnt "
                 "&& cd /mnt && sha256sum -c /tmp/original")
    check(guest, "test -s EFI/WnixOS/wnix.efi && test ! -e EFI/BOOT "
                 "&& grep -Fxq 'efi /EFI/WnixOS/wnix.efi' loader/entries/wnix-os.conf")
    check(guest, r"""ix=$(efibootmgr | sed -n 's/^Boot\([[:xdigit:]]\{4\}\)\* Wnix[[:space:]].*/\1/p') """
                 '&& test -n "$ix" && efibootmgr | grep -Fx "BootOrder: $(cat /tmp/order),$ix"')
    check(guest, "cd / && umount /mnt && sync")
    guest.send("reboot -f\r")
    guest.expect(pexpect.EOF)


def boot(guest, grub):
    manager = "GRUB" if grub else "systemd-boot"
    print(f"Selecting Wnix in {manager} without the ISO", flush=True)
    if grub:
        guest.expect_exact("Other OS")
        guest.expect_exact(" Wnix ")
        guest.expect_exact("automatically in")
        # A first key can dismiss the countdown without moving the selection.
        for _ in range(3):
            guest.send("\x1b[B")
            if guest.expect_exact(["*Wnix", pexpect.TIMEOUT], timeout=3) == 0:
                break
        else:
            raise RuntimeError("GRUB did not highlight Wnix")
    else:
        # systemd-boot sorts entries before showing the selected default.
        first = guest.expect_exact(["Other OS", " Wnix "])
        guest.expect_exact("Boot in ")
        guest.send("\x1b[B" if first == 0 else "\x1b[A")
    guest.send("\r")
    # Limine positions each character with its own ANSI cursor command.
    guest.expect(r"(?:\x1b\[[0-9;]*[Hm])*".join(map(re.escape, "Wnix (serial)")))
    guest.send("\x1b[B\r")
    guest.expect_exact("Enter passphrase for ")
    guest.send("secret\r")
    guest.expect_exact("wnix # ")
    check(guest, "grep -q ' / ext4 ' /proc/mounts && grep -q ' /home/jason/Desktop btrfs ' "
                 "/proc/mounts && grep -qx retained /home/jason/Desktop/sentinel")
    guest.send("reboot -f\r")
    guest.expect(pexpect.EOF)


def grub_image(work):
    path = work / "grubx64.efi"
    subprocess.run(["grub-mkimage", "-o", str(path), "-O", "x86_64-efi", "-p", "/EFI/test",
                    "part_gpt", "fat", "normal", "linux", "chain", "echo", "test", "configfile",
                    "search", "search_label", "serial", "terminal", "reboot", "halt"], check=True)
    return path


def main(iso, grub):
    qemu = shutil.which("qemu-system-x86_64") or sys.exit("Install qemu-system-x86_64")
    share = Path(qemu).resolve().parents[1] / "share/qemu"
    code = firmware("OVMF_CODE", share / "edk2-x86_64-code.fd", "/usr/share/edk2/x64/OVMF_CODE.4m.fd", "/usr/share/OVMF/OVMF_CODE_4M.fd")
    variables = firmware("OVMF_VARS", share / "edk2-i386-vars.fd", "/usr/share/edk2/x64/OVMF_VARS.4m.fd", "/usr/share/OVMF/OVMF_VARS_4M.fd")
    with tempfile.TemporaryDirectory(prefix="xp-uefi.") as directory:
        work = Path(directory)
        manager = grub_image(work) if grub else firmware(
            "SYSTEMD_BOOT", "/usr/lib/systemd/boot/efi/systemd-bootx64.efi",
            "/run/current-system/systemd/lib/systemd/boot/efi/systemd-bootx64.efi")
        # Hide the executable header from OVMF's disk partition probe.
        with (work / "manager.raw").open("wb") as disk:
            disk.seek(1 << 20)
            disk.write(manager.read_bytes())
            disk.truncate((disk.tell() + 511) // 512 * 512)
        shutil.copyfile(variables, work / "vars.fd")
        with (work / "disk.raw").open("wb") as disk:
            disk.truncate(5 << 30)
        with vm(work, code, "-drive", f"if=none,id=optical,media=cdrom,readonly=on,format=raw,file={iso}",
                "-device", "ide-cd,drive=optical,bootindex=1",
                "-drive", "if=virtio,format=raw,readonly=on,file=manager.raw") as guest:
            install(guest, grub)
        with vm(work, code) as guest:
            boot(guest, grub)
    print("xp UEFI installation test passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", nargs="?", type=Path, default=Path("wnix.iso"))
    parser.add_argument("--grub", action="store_true",
                        help="use GRUB from this host in place of systemd-boot")
    args = parser.parse_args()
    main(args.iso.resolve(strict=True), args.grub)
