#!/usr/bin/env python3
"""Boot the raw USB image, install to a disposable GPT disk, and boot Wnix.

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
    answer(vm, "Desktop [1]", "2" if cinnamon else "")
    answer(vm, "Package manager [1]", {"nix": "", "pacman": "2", "emerge": "3"}[manager])
    if cinnamon:
        answer(vm, "Login name (Enter cancels)", "desktoptest")
        answer(vm, "Login password (Enter cancels)", "vm-only-password")
        answer(vm, "Confirm password", "vm-only-password")
        if "vm-only-password" in vm.before:
            raise RuntimeError("The desktop password was echoed")
    print("Booted Wnix from the read-only USB image", flush=True)
    if not shared:
        answer(vm, "Storage [1]", "3" if plain else "2")
        answer(vm, "Disk number", "1")
        for device in ("vda", "vda2", "vda1"):
            answer(vm, "Type ERASE /dev/" + device, "ERASE /dev/" + device)
        if not plain:
            answer(vm, "Type 'yes' in capital letters", "YES")
            answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
            answer(vm, "Verify passphrase:", "test-only-password")
            answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
        vm.expect_exact("Wnix installed.")
        live_shell(vm)
        check(vm, "mount -t vfat /dev/vda1 /mnt && test -s /mnt/EFI/BOOT/BOOTX64.EFI && umount /mnt")
        print("Guided installation completed", flush=True)
        vm.sendline("sync && reboot -f")
        vm.expect(pexpect.EOF)
        return
    answer(vm, "Storage [1]", "shell")
    vm.expect_exact("# ")
    # All partitioning, formatting and firmware commands run inside the guest.
    esp_size, target_size = ("512M", "10G") if cinnamon else ("128M", "3G")
    check(vm, rf"printf 'label: gpt\nsize={esp_size},type=U,name=EFI\nsize={target_size},name=ix\ntype=L,name=Data\n' | sfdisk /dev/vda")
    check(vm, "udevadm settle && mkfs.fat -F32 -n EFI /dev/vda1 && mount -t vfat /dev/vda1 /mnt")
    check(vm, "mkdir -p /mnt/EFI/{nixos,wnix,BOOT,ix,GRUB,limine} /mnt/loader/entries")
    check(vm, "echo original | tee /mnt/EFI/nixos/nixos.efi /mnt/EFI/wnix/wnix.efi "
              "/mnt/EFI/BOOT/BOOTX64.EFI /mnt/loader/entries/other.conf /mnt/EFI/ix/ix.efi "
              "/mnt/EFI/GRUB/grub.cfg /mnt/EFI/limine/limine_x64.efi && "
              "sha256sum /mnt/EFI/*/* /mnt/loader/entries/* >/tmp/before && umount /mnt")
    check(vm, "printf test | cryptsetup luksFormat -q --pbkdf pbkdf2 --iter-time 100 /dev/vda3 -")
    check(vm, "printf test | cryptsetup open /dev/vda3 keep --key-file -")
    check(vm, "mkfs.ext4 -q /dev/mapper/keep && mount -t ext4 /dev/mapper/keep /mnt && "
              "echo retained >/mnt/marker && umount /mnt && cryptsetup close keep")
    if not advanced:
        # Deliberately choose a different, populated encrypted sibling. It must
        # fail read-only, retaining both its marker and original LUKS header.
        check(vm, "dd if=/dev/vda3 bs=1M count=16 status=none | sha256sum >/tmp/header")
        vm.sendline("/opt/xp/bin/xp-tui --source /opt/ix --root /dev/vda3 --esp /dev/vda1 --mode luks-keep")
        answer(vm, "Type /dev/vda3 to install", "/dev/vda3")
        answer(vm, "Enter passphrase for /dev/vda3:", "test")
        vm.expect_exact("contains existing files")
        vm.expect_exact("# ")
        check(vm, "dd if=/dev/vda3 bs=1M count=16 status=none | sha256sum -c /tmp/header && "
                  "printf test | cryptsetup open --readonly /dev/vda3 keep --key-file - && "
                  "mount -t ext4 -o ro,noload /dev/mapper/keep /mnt && grep -x retained /mnt/marker && "
                  "test ! -e /mnt/init && umount /mnt && cryptsetup close keep")
        print("Refused a populated LUKS sibling without changing its header or files", flush=True)
        check(vm, "printf secret | cryptsetup luksFormat -q --type luks2 --pbkdf pbkdf2 --iter-time 100 /dev/vda2 -")
        check(vm, "printf secret | cryptsetup open /dev/vda2 target --key-file -")
        check(vm, "mkfs.btrfs -q -L ix /dev/mapper/target && blkid -s UUID -o value /dev/mapper/target "
                  ">/tmp/btrfs.uuid && cryptsetup close target && cryptsetup luksUUID /dev/vda2 >/tmp/luks.uuid")
    vm.sendline("efibootmgr")
    vm.expect(r"BootOrder: ([0-9A-Fa-f,]+)\r")
    order = vm.match[1]
    answer(vm, "# ", "exit")

    if advanced:
        answer(vm, "Storage [1]", "4")
        answer(vm, "Root partition device", "/dev/vda2")
        answer(vm, "EFI System Partition device:", "/dev/vda1")
        vm.expect(r"(\d+)\. Erase the partition and format it as ext4")
        answer(vm, "How should xp prepare", vm.match[1])
        answer(vm, "Keep the existing files", "y")
        answer(vm, "Existing LUKS data partition", "/dev/vda3")
        answer(vm, "Mount at", "/home/jason/Desktop")
        answer(vm, "Existing LUKS data partition")
        answer(vm, "Type ERASE /dev/vda2", "ERASE /dev/vda2")
    else:
        answer(vm, "Storage [1]")
        answer(vm, "Root partition (Enter cancels)", "1")
        answer(vm, "EFI partition [1]")
        answer(vm, "Type /dev/vda2 to install", "/dev/vda2")
        answer(vm, "Enter passphrase for /dev/vda2:", "secret")
    vm.expect_exact("Wnix installed.")
    live_shell(vm)
    check(vm, "mount -t vfat /dev/vda1 /mnt && sha256sum -c /tmp/before && "
              "test -s /mnt/EFI/WnixOS/wnix.efi && grep -F 'chainloader /EFI/WnixOS/wnix.efi' "
              "/mnt/EFI/WnixOS/grub.cfg && grep -Fx 'efi /EFI/WnixOS/wnix.efi' "
              "/mnt/loader/entries/wnix-os.conf && grep -F -- '--label --set=root EFI' /mnt/EFI/WnixOS/grub.cfg "
              "&& ! grep -i uuid /mnt/EFI/WnixOS/{grub.cfg,limine.conf} && umount /mnt")
    if not advanced:
        check(vm, 'test "$(cryptsetup luksUUID /dev/vda2)" = "$(cat /tmp/luks.uuid)" && '
                  'printf secret | cryptsetup open /dev/vda2 target --key-file - && '
                  'test "$(blkid -s UUID -o value /dev/mapper/target)" = "$(cat /tmp/btrfs.uuid)" && '
                  'cryptsetup close target')
    vm.sendline("efibootmgr")
    vm.expect(r"BootOrder: " + order + r",([0-9A-Fa-f]{4})\r")
    number = vm.match[1]
    vm.expect_exact(f"Boot{number}* Wnix\t")
    vm.expect_exact(r"\EFI\WnixOS\wnix.efi")
    vm.expect_exact("# ")
    if cinnamon:
        check(vm, "mount -t vfat /dev/vda1 /mnt && test -s /mnt/EFI/WnixOS/desktop-linux && "
                  "test -s /mnt/EFI/WnixOS/desktop-initrd && grep -F 'Wnix (Cinnamon)' /mnt/EFI/WnixOS/limine.conf "
                  "&& grep -F 'cryptdevice=PARTLABEL=ix:ix-root' /mnt/EFI/WnixOS/limine.conf && umount /mnt")
    check(vm, "efibootmgr -n " + number)
    print("ESP and boot order preserved, booting the new Wnix entry once", flush=True)
    vm.sendline("sync && reboot -f")
    vm.expect(pexpect.EOF)


def verify(vm, ports):
    # Limine positions each character separately over serial.
    vm.expect(r"(?:\x1b\[[0-9;]+[Hm])*".join(map(re.escape, "Wnix (serial)")))
    vm.send("\x1b[B" * (2 if cinnamon else 1) + "\r")
    if shared:
        if advanced:
            answer(vm, "Enter passphrase for /dev/vda3:", "test")
        else:
            answer(vm, "Enter passphrase for /dev/vda2:", "secret")
    elif not plain:
        answer(vm, "Enter passphrase for /dev/vda2:", "test-only-password")
    vm.expect(r"Lease of [0-9.]+ obtained")
    vm.expect_exact("wnix # ")
    print("Installed disk booted with wired DHCP", flush=True)
    if shared:
        if advanced:
            check(vm, "grep -x retained /home/jason/Desktop/marker")
        else:
            check(vm, "grep -F ' / btrfs ' /proc/mounts && grep -F ix-root /etc/crypttab")
        if cinnamon:
            check(vm, "test -x /pkg/arch/usr/bin/cinnamon && test -x /pkg/arch/usr/bin/lightdm && "
                      "grep -q '^desktoptest:x:1000:' /pkg/arch/etc/passwd && "
                      "grep -q '^desktoptest:[$]6[$]' /pkg/arch/etc/shadow && "
                      "test -d /pkg/arch/home/desktoptest && test -d /pkg/nix && "
                      "test -L /pkg/arch/etc/systemd/system/display-manager.service && "
                      "! grep -i uuid /pkg/arch/etc/fstab")
            check(vm, "test -x /pkg/arch/usr/local/bin/voxtype && test -x /pkg/arch/usr/local/bin/wnix-talk && "
                      "test -L /pkg/arch/etc/systemd/user/graphical-session.target.wants/voxtype.service && "
                      "test -s /pkg/arch/home/desktoptest/.config/voxtype/config.toml && "
                      "test -L /pkg/arch/home/desktoptest/.local/share/voxtype/models/ggml-base.en.bin && "
                      "test -s /pkg/arch/usr/local/share/wnix/ggml-base.en.bin")
            print("Verified Cinnamon dictation, user settings and offline model", flush=True)
        desktop = "cinnamon" if cinnamon else "tty"
        check(vm, f"grep -x desktop={desktop} /etc/wnix/preferences && "
              f"grep -x manager={manager} /etc/wnix/preferences")
    if manager == "pacman":
        check(vm, "pacman -Q pacman archlinux-keyring")
    elif manager == "emerge":
        check(vm, "test -x /lib/wnix-stage3/gpgv && test -x /bin/emerge")
    check(vm, "! grep -i uuid /etc/fstab && grep -E 'LABEL=|ix-root' /etc/fstab")
    vm.sendline("cat /etc/ix-ports && codex --version")
    vm.expect_exact("\nsys/toybox\r")
    vm.expect(r"\n(codex-cli [0-9.]+)\r")
    if ["sys/toybox", *vm.before.split()] != ports:
        raise RuntimeError("Installed /etc/ix-ports differs from logos: " + vm.before)
    vm.expect_exact("wnix # ")
    check(vm, "nix --version && test -f /src/ix/logos")
    if manager == "nix":
        check(vm, "lord pkg pin")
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
              "sed -i 's/hwsim.radios=0/hwsim.radios=2/g' /boot/EFI/WnixOS/limine.conf && umount /boot")
        vm.sendline("sync && reboot -f")
        vm.expect(pexpect.EOF)


def wifi_boot(vm):
    from wireless import verify_wifi
    vm.expect(r"(?:\x1b\[[0-9;]+[Hm])*".join(map(re.escape, "Wnix (serial)")))
    vm.send("\x1b[B\r")
    vm.expect_exact("wnix # ")
    verify_wifi(vm)


interactive = sys.argv[1:2] == ["--try"]
if interactive:
    sys.argv.pop(1)
advanced = not interactive and bool(os.getenv("ADVANCED"))
cinnamon = not interactive and os.getenv("CINNAMON") == "1"
if cinnamon and advanced:
    sys.exit("Run Cinnamon and advanced storage tests separately")
shared = cinnamon or advanced or (not interactive and bool(os.getenv("SHARED")))
manager = os.getenv("MANAGER", "pacman" if shared and not cinnamon else "nix")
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
            disk.truncate((13 if cinnamon else 8) * 1024**3)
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
