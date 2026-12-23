#!/usr/bin/env python3
"""Boot the raw USB image, install to a disposable GPT disk, and boot ix.

Adapted from vendor/ix/tests/iso. Usage: make smoke, SHARED=1 make smoke or PLAIN=1 make smoke.
Requires Python with pexpect, qemu-system-x86_64 and an x86-64 OVMF pair.
Set OVMF_CODE and OVMF_VARS to override QEMU's bundled firmware.
"""
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path

import pexpect


def boot(*devices):
    vm = pexpect.spawn("qemu-system-x86_64", [
        "-machine", "q35,accel=kvm:tcg", "-cpu", "host" if os.access("/dev/kvm", os.W_OK) else "max", "-m", "4096", "-smp", "2",
        "-display", "none", "-monitor", "none", "-no-reboot",
        # Forward Ctrl+C to Codex instead of interrupting QEMU.
        "-chardev", "stdio,id=tty,signal=off", "-serial", "chardev:tty",
        "-drive", "if=pflash,format=raw,readonly=on,file=code.fd",
        "-drive", "if=pflash,format=raw,file=vars.fd",
        "-drive", "if=virtio,format=raw,file=disk.raw", "-device", "virtio-rng-pci",
        "-nic", "user,model=e1000", *devices,
    ], timeout=180, echo=False, encoding="utf8", codec_errors="replace")
    if os.getenv("VERBOSE"):
        vm.logfile_read = sys.stdout
    return vm


def answer(vm, prompt, text=""):
    vm.expect_exact(prompt)
    vm.send(text + "\r")


def live_shell(vm):
    answer(vm, "or type shell:", "shell")
    vm.expect_exact("# ")


def check(vm, command):
    vm.sendline(command + " && echo WNIX-'PASS' || echo WNIX-'FAIL'")
    vm.expect(r"WNIX-(PASS|FAIL)\r")
    if vm.match[1] != "PASS":
        raise RuntimeError(vm.before)
    vm.expect_exact("# ")


def install(vm):
    vm.expect_exact("Serial installer")
    vm.expect_exact("automatically in")
    vm.send("\x1b[B\r")
    answer(vm, "Desktop [1]", "3" if shared else "")
    answer(vm, "Package manager [1]", "2" if shared else "")
    print("Booted Wnix from the read-only USB image", flush=True)
    if not shared:
        answer(vm, "Storage [1]", "3" if plain else "")
        answer(vm, "Disk number", "1")
        for device in ("vda", "vda2", "vda1"):
            answer(vm, "Type ERASE /dev/" + device, "ERASE /dev/" + device)
        if not plain:
            answer(vm, "Type 'yes' in capital letters", "YES")
            answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
            answer(vm, "Verify passphrase:", "test-only-password")
            answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
        vm.expect_exact("ix installed.")
        live_shell(vm)
        check(vm, "mount -t vfat /dev/vda1 /mnt && test -s /mnt/EFI/BOOT/BOOTX64.EFI && umount /mnt")
        print("Guided installation completed", flush=True)
        vm.sendline("sync && reboot -f")
        vm.expect(pexpect.EOF)
        return
    answer(vm, "Storage [1]", "shell")
    vm.expect_exact("# ")
    # All partitioning, formatting and firmware commands run inside the guest.
    check(vm, r"printf 'label: gpt\nsize=128M,type=U\nsize=3G\n+\n' | sfdisk /dev/vda")
    check(vm, "udevadm settle && mkfs.fat -F32 /dev/vda1 && mount -t vfat /dev/vda1 /mnt")
    check(vm, "mkdir -p /mnt/EFI/nixos /mnt/EFI/wnix /mnt/EFI/BOOT /mnt/loader/entries")
    check(vm, "echo original | tee /mnt/EFI/nixos/nixos.efi /mnt/EFI/wnix/wnix.efi "
              "/mnt/EFI/BOOT/BOOTX64.EFI /mnt/loader/entries/other.conf && "
              "sha256sum /mnt/EFI/*/* /mnt/loader/entries/* >/tmp/before && umount /mnt")
    check(vm, "printf test | cryptsetup luksFormat -q --pbkdf pbkdf2 --iter-time 100 /dev/vda3 -")
    check(vm, "printf test | cryptsetup open /dev/vda3 keep --key-file -")
    check(vm, "mkfs.ext4 -q /dev/mapper/keep && mount -t ext4 /dev/mapper/keep /mnt && "
              "echo retained >/mnt/marker && umount /mnt && cryptsetup close keep")
    vm.sendline("efibootmgr")
    vm.expect(r"BootOrder: ([0-9A-Fa-f,]+)\r")
    order = vm.match[1]
    answer(vm, "# ", "exit")

    answer(vm, "Storage [1]", "2")
    answer(vm, "Root partition device", "/dev/vda2")
    answer(vm, "EFI System Partition device:", "/dev/vda1")
    vm.expect(r"(\d+)\. Erase the partition and format it as ext4")
    answer(vm, "How should xp prepare", vm.match[1])
    answer(vm, "Keep the existing files", "y")
    answer(vm, "Existing LUKS data partition", "/dev/vda3")
    answer(vm, "Mount at", "/home/jason/Desktop")
    answer(vm, "Existing LUKS data partition")
    answer(vm, "Type ERASE /dev/vda2", "ERASE /dev/vda2")
    vm.expect_exact("ix installed.")
    live_shell(vm)
    check(vm, "mount -t vfat /dev/vda1 /mnt && sha256sum -c /tmp/before && "
              "test -s /mnt/EFI/ix/ix.efi && grep -Fx 'efi /EFI/ix/ix.efi' "
              "/mnt/loader/entries/ix.conf && umount /mnt")
    vm.sendline("efibootmgr")
    vm.expect(r"BootOrder: " + order + r",([0-9A-Fa-f]{4})\r")
    number = vm.match[1]
    vm.expect_exact(f"Boot{number}* ix\t")
    vm.expect_exact(r"\EFI\ix\ix.efi")
    vm.expect_exact("# ")
    check(vm, "efibootmgr -n " + number)
    print("ESP and boot order preserved, booting the new ix entry once", flush=True)
    vm.sendline("sync && reboot -f")
    vm.expect(pexpect.EOF)


def verify(vm, ports):
    # Limine positions each character separately over serial.
    vm.expect(r"(?:\x1b\[[0-9;]+[Hm])*".join(map(re.escape, "ix (serial)")))
    vm.send("\x1b[B\r")
    if shared:
        answer(vm, "Enter passphrase for /dev/vda3:", "test")
    elif not plain:
        answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
    vm.expect(r"Lease of [0-9.]+ obtained")
    vm.expect_exact("wnix # ")
    print("Installed disk booted with wired DHCP", flush=True)
    if shared:
        check(vm, "grep -x retained /home/jason/Desktop/marker && "
              "grep -x desktop=cinnamon /etc/wnix/preferences && "
              "grep -x manager=pacman /etc/wnix/preferences")
    vm.sendline("cat /etc/ix-ports && codex --version")
    vm.expect_exact("\nsys/toybox\r")
    vm.expect(r"\n(codex-cli [0-9.]+)\r")
    if ["sys/toybox", *vm.before.split()] != ports:
        raise RuntimeError("Installed /etc/ix-ports differs from logos: " + vm.before)
    vm.expect_exact("wnix # ")
    check(vm, "nix --version && lord pkg pin && test -f /src/ix/logos")
    check(vm, "lord packages show codex | grep -F 'lord connect codex' && lord todo")
    check(vm, "codex sandbox -- /bin/sh -c 'echo sandbox-ok' | grep sandbox-ok")
    vm.sendline("lord")
    vm.expect_exact("lord [Tab")
    vm.send("con\t\r")
    answer(vm, "Agent [Tab")
    vm.expect_exact("wnix # ")
    print("Verified the twelve ix ports, Nix, Codex sandbox, menu, catalog and roadmap", flush=True)
    if interactive:
        print("Disposable ix session. Ctrl-] exits and discards this VM. Avoid real credentials.", flush=True)
        vm.sendline("lord help")
        vm.interact()
        return
    if os.getenv("ONLINE"):
        check(vm, "lord packages install fzf && fzf --version && lord pkg list")
    if not interactive and os.getenv("WIFI"):
        # Only change the boot argument on the disposable VM disk.
        check(vm, "mount -t vfat /dev/vda1 /boot && "
              "sed -i 's/hwsim.radios=0/hwsim.radios=2/g' /boot/EFI/ix/limine.conf && umount /boot")
        vm.sendline("sync && reboot -f")
        vm.expect(pexpect.EOF)


def wifi_boot(vm):
    from wireless import verify_wifi
    vm.expect(r"(?:\x1b\[[0-9;]+[Hm])*".join(map(re.escape, "ix (serial)")))
    vm.send("\x1b[B\r")
    vm.expect_exact("wnix # ")
    verify_wifi(vm)


interactive = sys.argv[1:2] == ["--try"]
if interactive:
    sys.argv.pop(1)
shared = not interactive and bool(os.getenv("SHARED"))
plain = interactive or bool(os.getenv("PLAIN"))
if os.getenv("WIFI") and (shared or not plain):
    sys.exit("Use WIFI=1 PLAIN=1 make smoke for the radio test")


def main():
    if interactive and not sys.stdin.isatty():
        sys.exit("Run make try in an interactive terminal.")
    image = Path(sys.argv[1] if len(sys.argv) > 1 else "wnix.iso").resolve(strict=True)
    if not image.is_file():
        sys.exit("Expected a regular ISO file")
    logos = Path(__file__).resolve().parents[1] / "vendor/ix/logos"
    ports = [line.split()[0] for line in logos.read_text().splitlines()
             if line.split("#")[0].strip()][:len("conveniences")]
    qemu = shutil.which("qemu-system-x86_64") or sys.exit("Install qemu-system-x86_64")
    share = Path("/usr/share/edk2/x64")
    code = Path(os.environ.get("OVMF_CODE", share / "OVMF_CODE.4m.fd")).resolve(strict=True)
    nvram = Path(os.environ.get("OVMF_VARS", share / "OVMF_VARS.4m.fd")).resolve(strict=True)
    if interactive:
        print("Installing to a temporary, unencrypted 8 GiB VM disk. No host disks are attached.", flush=True)
    with tempfile.TemporaryDirectory(prefix="ix-test-") as work:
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
            verify(vm, ports)
        if not interactive and os.getenv("WIFI"):
            with boot() as vm:
                wifi_boot(vm)


if __name__ == "__main__":
    main()
