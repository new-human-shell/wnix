#!/usr/bin/env python3
"""Install Wnix and standalone ix on one disposable disk, then boot each system.

Run python3 tests/ix_base.py [wnix.iso]. Set IX_PLAIN=1 for a plain Btrfs root.
All block operations are serial input to QEMU. Only a temporary disk file and
a private copy of the UEFI variables are writable by the guest.
"""
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path

import pexpect

from boot import answer, boot, check, live_shell

ENCRYPTED = not os.getenv("IX_PLAIN")


def boot_order(vm):
    vm.sendline("efibootmgr")
    vm.expect(r"BootOrder: ([0-9A-Fa-f,]+)\r")
    order = vm.match[1]
    vm.expect_exact("# ")
    return order


def ix_shell(vm):
    answer(vm, "Action: ", "s")
    vm.expect_exact("# ")


def install(vm):
    vm.expect_exact("Serial installer")
    vm.expect_exact("automatically in")
    vm.send("\x1b[B\r")
    answer(vm, "Desktop [1]", "1")
    answer(vm, "Package manager [1]", "1")
    answer(vm, "Storage [1]", "shell")
    vm.expect_exact("# ")
    check(vm, r"printf 'label: gpt\nsize=192M,type=U,name=EFI\nsize=3G,name=WnixOS\ntype=L,name=ix\n' | sfdisk /dev/vda")
    check(vm, "udevadm settle && mkfs.fat -F32 -n EFI /dev/vda1 && mkfs.ext4 -q -L WnixOS /dev/vda2")
    check(vm, "mount -t vfat /dev/vda1 /mnt && mkdir -p /mnt/EFI/{nixos,GRUB,BOOT} && "
              "echo keep | tee /mnt/EFI/nixos/nixos.efi /mnt/EFI/GRUB/grub.cfg /mnt/EFI/BOOT/BOOTX64.EFI && "
              "sha256sum /mnt/EFI/*/* >/tmp/before && umount /mnt")
    if ENCRYPTED:
        check(vm, "printf disposable | cryptsetup luksFormat -q --type luks2 --pbkdf pbkdf2 "
                  "--iter-time 100 --label ix /dev/vda3 - && printf disposable | "
                  "cryptsetup open /dev/vda3 target --key-file - && mkfs.btrfs -q -L ix /dev/mapper/target && "
                  "cryptsetup close target && dd if=/dev/vda3 bs=1M count=16 status=none | sha256sum >/tmp/header")
    else:
        check(vm, "mkfs.btrfs -q -L ix /dev/vda3")
    initial = boot_order(vm)
    vm.sendline("exit")
    answer(vm, "Storage [1]")
    answer(vm, "Root partition (Enter cancels)", "1")
    answer(vm, "EFI partition [1]")
    answer(vm, "Type /dev/vda2 to install", "/dev/vda2")
    vm.expect_exact("Wnix installed.")
    live_shell(vm)
    order = boot_order(vm)
    assert order.rpartition(",")[0] == initial, (initial, order)
    check(vm, "mount -t vfat /dev/vda1 /mnt && sha256sum -c /tmp/before && "
              "test -s /mnt/EFI/WnixOS/wnix.efi && sha256sum /mnt/EFI/*/* /mnt/loader/entries/* >/tmp/wnix && umount /mnt")
    print("Wnix installed, shared ESP files and boot order recorded", flush=True)
    vm.sendline("exit")
    vm.expect(r"([23]) +ix base system")
    answer(vm, "Desktop [1]", vm.match[1])
    answer(vm, "Action: ")
    answer(vm, "Root number", "/dev/vda2")
    answer(vm, "EFI number", "1")
    vm.expect_exact("contains existing files")
    print("ix refused the populated Wnix root", flush=True)
    answer(vm, "Action: ")
    answer(vm, "Root number", "/dev/vda3")
    answer(vm, "EFI number", "1")
    answer(vm, "Type /dev/vda3 to install", "/dev/vda3")
    if ENCRYPTED:
        answer(vm, "Enter passphrase for /dev/vda3:", "disposable")
    vm.expect_exact("ix installed.")
    ix_shell(vm)
    if ENCRYPTED:
        check(vm, "dd if=/dev/vda3 bs=1M count=16 status=none | sha256sum -c /tmp/header")
    check(vm, "mount -t vfat /dev/vda1 /mnt && sha256sum -c /tmp/wnix && test -s /mnt/EFI/ix/ix.efi && "
              "grep -Fx 'efi /EFI/ix/ix.efi' /mnt/loader/entries/ix.conf && "
              "grep -F 'chainloader /EFI/ix/ix.efi' /mnt/EFI/ix/grub.cfg && "
              "grep -F -- \"--label --set=root 'EFI'\" /mnt/EFI/ix/grub.cfg && "
              "grep -F 'PARTLABEL=ix' /mnt/EFI/ix/limine.conf && ! grep -i uuid /mnt/EFI/ix/{limine.conf,grub.cfg}")
    check(vm, "umount /mnt")
    new = boot_order(vm)
    assert new.rpartition(",")[0] == order, (order, new)
    # Boot ix once, then use the original order (Wnix) on the next power-on.
    check(vm, "efibootmgr -n " + new.rpartition(",")[2])
    print("ix installed, earlier ESP files and boot order preserved", flush=True)
    vm.sendline("sync && reboot -f")
    vm.expect(pexpect.EOF)


def serial(vm, name):
    vm.expect(r"(?:\x1b\[[0-9;]+[Hm])*".join(map(re.escape, name + " (serial)")))
    vm.send("\x1b[B\r")


def verify_ix(vm):
    serial(vm, "ix")
    if ENCRYPTED:
        answer(vm, "Enter passphrase for /dev/vda3:", "disposable")
    vm.expect(r"Lease of [0-9.]+ obtained")
    vm.expect_exact("Sign in with Device Code")
    vm.expect_exact("\x1b[?2026l")
    vm.sendcontrol("c")
    if vm.expect_exact(["ix # ", pexpect.TIMEOUT], timeout=3):
        vm.sendcontrol("c")
        vm.expect_exact("ix # ", timeout=10)
    check(vm, "test ! -e /bin/lord && test ! -e /etc/wnix && test ! -e /bin/wnix-pkg && "
              "test ! -e /bin/pacman && test ! -e /bin/emerge && test -x /bin/wifi && test -x /bin/bootstrap")
    check(vm, "test \"$(wc -l < /etc/ix-ports)\" -eq 12 && grep -Fx sys/xp /etc/ix-ports && "
              "grep -F 'LABEL=EFI /boot' /etc/fstab && ! grep -i uuid /etc/fstab /proc/cmdline")
    if ENCRYPTED:
        check(vm, "grep -F 'ix-root PARTLABEL=ix none luks' /etc/crypttab")
    check(vm, "nix --version && codex --version && cd /src/ix && make tiny && test -x mnt/bin/box && test -s mnt/boot/linux")
    print("Standalone ix booted, offered Codex and rebuilt tiny without Wnix additions", flush=True)
    vm.sendline("sync && reboot -f")
    vm.expect(pexpect.EOF)


def main():
    image = Path(sys.argv[1] if len(sys.argv) > 1 else "wnix.iso").resolve(strict=True)
    if not image.is_file():
        sys.exit("Expected a regular ISO file")
    firmware = Path("/usr/share/edk2/x64")
    code = Path(os.getenv("OVMF_CODE", firmware / "OVMF_CODE.4m.fd")).resolve(strict=True)
    nvram = Path(os.getenv("OVMF_VARS", firmware / "OVMF_VARS.4m.fd")).resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="wnix-ix-") as work:
        os.chdir(work)
        Path("usb.iso").symlink_to(image)
        Path("code.fd").symlink_to(code)
        shutil.copyfile(nvram, "vars.fd")
        with open("disk.raw", "xb") as disk:
            disk.truncate(8 * 1024**3)
        with boot("-device", "qemu-xhci", "-drive", "if=none,id=usb,format=raw,readonly=on,file=usb.iso",
                  "-device", "usb-storage,drive=usb,bootindex=1") as vm:
            install(vm)
        with boot() as vm:
            verify_ix(vm)
        with boot() as vm:
            serial(vm, "Wnix")
            vm.expect_exact("wnix # ")
            check(vm, "test -x /bin/lord && grep -Fx desktop=tty /etc/wnix/preferences")
            print("Original Wnix root still boots after installing ix", flush=True)


if __name__ == "__main__":
    main()
