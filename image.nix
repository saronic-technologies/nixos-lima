{
  config,
  modulesPath,
  pkgs,
  ...
}:
{
  imports = [
    "${modulesPath}/profiles/qemu-guest.nix"
  ];

  nix = {
    channel.enable = false;
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "flakes"
        "nix-command"
      ];
      min-free = "8G";
      max-free = "32G";

      trusted-users = [ "@wheel" ];
    };
  };

  services.openssh.enable = true;

  security.sudo.wheelNeedsPassword = false;

  boot = {
    growPartition = true;
    kernelParams = [ "console=tty0" ];
    loader = {
      efi.canTouchEfiVariables = false;
      systemd-boot.enable = true;
    };
  };

  fileSystems = {
    "/boot" = {
      device = "/dev/disk/by-label/ESP";
      fsType = "vfat";
      options = [
        "discard"
        "noatime"
        "umask=0077"
      ];
    };
    "/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
      autoResize = true;
      options = [
        "discard"
        "noatime"
        "nodiratime"
      ];
    };
    # nofail lets the image boot in CI, where there is no Rosetta share.
    "${config.virtualisation.rosetta.mountPoint}".options = [ "nofail" ];
  };

  environment.systemPackages = with pkgs; [
    gitMinimal
  ];

  virtualisation.rosetta = {
    enable = true;
    mountTag = "vz-rosetta";
  };

  # virtio-blk reports rotational=1 by default even when the host disk is an
  # SSD; fix that and disable the guest I/O scheduler so queuing is left to the host.
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="vd[a-z]", ATTR{queue/rotational}="0", ATTR{queue/scheduler}="none"
  '';

  system.stateVersion = "26.05";
}
