{ lib, pkgs, ... }:
{
  imports = [
    ../modules/conf/nvidia-cuda.nix
  ];

  boot.kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
}
