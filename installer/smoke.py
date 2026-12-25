#!/usr/bin/env python3
"""Offline install and second boot with private EFI variables and a disposable disk."""
from contextlib import contextmanager
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

import pexpect


PASSWORD = "test-only-password"


def live_kernel(image, work):
    """Use the ISO's real kernel and arguments, plus the serial test console."""
    def extract(src, name):
        output = work / name
        subprocess.run(["xorriso", "-osirrox", "on", "-indev", str(image),
                        "-extract", src, str(output)], check=True, stderr=subprocess.PIPE)
        return output

    grub = extract("/EFI/BOOT/grub.cfg", "grub.cfg").read_text()
    kernel, options, initrd = re.search(
        r"^\s*linux (/boot/\S+) (.*)\n\s*initrd (/boot/\S+)", grub, re.M).groups()
    options = options.replace("${isoboot}", "").strip()
    return [
        "-kernel", str(extract(kernel, "kernel")),
        "-initrd", str(extract(initrd, "initrd")),
        "-append", options + " wnix.serial console=tty0 console=ttyS0,115200n8",
        "-cdrom", str(image),
    ]


@contextmanager
def boot(work, *extra):
    vm = pexpect.spawn("qemu-system-x86_64", [
        "-machine", "q35,accel=kvm:tcg", "-cpu", "host" if os.access("/dev/kvm", os.W_OK) else "max",
        "-smp", "4", "-m", "6144", "-nic", "none", "-display", "none",
        "-serial", "stdio", "-monitor", "none", "-no-reboot",
        "-drive", "if=pflash,format=raw,readonly=on,file=code.fd",
        "-drive", "if=pflash,format=raw,file=vars.fd",
        "-drive", "if=virtio,format=raw,file=disk.raw", "-device", "virtio-rng-pci", *extra,
    ], cwd=str(work), timeout=300, encoding="utf8", codec_errors="replace", echo=False)
    try:
        if os.getenv("VERBOSE"):
            vm.logfile_read = sys.stdout
        yield vm
    finally:
        vm.close(force=True)


def respond(vm, prompt, answer=""):
    if vm.expect_exact([prompt, "wnix stopped."]):
        vm.expect_exact("Press Enter")
        raise RuntimeError(vm.before)
    vm.send(answer + "\r")


def install(vm):
    respond(vm, "Choice [Enter/Space/t/s/q]")
    respond(vm, "Target disk (full path)", "/dev/vda")
    respond(vm, "Password: ", PASSWORD)
    respond(vm, "Repeat password: ", PASSWORD)
    respond(vm, "Type erase /dev/vda to continue", "erase /dev/vda")
    if PASSWORD in vm.before:
        raise RuntimeError("Password echoed by the installer")
    print("Booted the offline installer. Writing only the disposable disk.", flush=True)
    vm.timeout = 1800
    respond(vm, "Reboot now?", "n")
    vm.timeout = 180
    # Only the disposable disk needs a serial console on the second boot.
    vm.expect_exact("Choice [Enter/Space/t/s/q]")
    vm.send("s")
    vm.expect(r"#\s")
    vm.sendline("mkdir -p /mnt && mount /dev/vda1 /mnt && "
                "sed -i '/^options /s/$/ console=tty0 console=ttyS0,115200n8/' "
                "/mnt/loader/entries/*.conf && umount /mnt && systemctl poweroff")
    vm.expect(pexpect.EOF)
    print("Installation complete. Booting without the USB.", flush=True)


def verify(vm):
    vm.expect(r"(?i)(please enter|passphrase|unlock disk|passphrase for)")
    vm.send(PASSWORD + "\r")
    respond(vm, "login:", "wnix")
    respond(vm, "Password:", PASSWORD)
    vm.expect(r"\$\s")
    vm.sendline("test -d /etc/nixos && test -f /etc/NIXOS && "
                "test -e /dev/mapper/wnix-root && nix --version && "
                "echo DOUBLE-'UNIX-OK' || echo DOUBLE-'UNIX-FAIL'")
    if vm.expect_exact(["DOUBLE-UNIX-OK", "DOUBLE-UNIX-FAIL"]):
        raise RuntimeError("The installed system failed verification.")
    print("Verified EFI boot, disk unlock, wnix login, Nix and the installed source.")


def main():
    iso = Path(sys.argv[1] if len(sys.argv) > 1 else "wnix.iso").resolve(strict=True)
    if not iso.is_file():
        sys.exit("Pass a regular wnix ISO file.")
    qemu = shutil.which("qemu-system-x86_64") or sys.exit("Install QEMU first.")
    fw = Path(qemu).resolve().parents[1] / "share/qemu"
    with tempfile.TemporaryDirectory(prefix="wnix-smoke-") as tmp:
        work = Path(tmp)
        shutil.copyfile(os.environ.get("OVMF_CODE", fw / "edk2-x86_64-code.fd"), work / "code.fd")
        shutil.copyfile(os.environ.get("OVMF_VARS", fw / "edk2-i386-vars.fd"), work / "vars.fd")
        with (work / "disk.raw").open("xb") as disk:
            disk.truncate(64 * 1024**3)
        with boot(work, *live_kernel(iso, work)) as vm:
            install(vm)
        with boot(work) as vm:
            verify(vm)


if __name__ == "__main__":
    main()
