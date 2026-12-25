# The prebuilt system can boot offline without evaluating a host-specific Nix
# expression. The installer reserves both GPT names before it creates the disk.
{ ... }:
{
  hardware.enableAllHardware = true;
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 6;
      editor = false;
    };
    # Install the removable-media fallback on our own ESP. Never reorder the
    # firmware's existing boot options.
    efi.canTouchEfiVariables = false;
  };

  boot.initrd.luks.devices.wnix-root.device = "/dev/disk/by-partlabel/wnix-root";
  fileSystems."/" = {
    device = "/dev/mapper/wnix-root";
    fsType = "btrfs";
    options = [ "compress=zstd" "noatime" ];
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-partlabel/wnix-esp";
    fsType = "vfat";
    options = [ "umask=0077" ];
  };
}
