{ esp ? "/boot" }:

{
  boot.loader.efi = {
    canTouchEfiVariables = true;
    efiSysMountPoint = esp;
  };

  boot.loader.grub = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = false;
    mirroredBoots = [
      {
        path = "/boot/wnix";
        efiSysMountPoint = esp;
        efiBootloaderId = "wnix";
        devices = [ "nodev" ];
      }
    ];
  };
}
