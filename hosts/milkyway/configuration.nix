{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/profiles/minimal.nix"
    ../modules/conf/wsl-nvidia.nix
  ];

  conf.wsl-nvidia.enable = true;
  boot.tmp.useTmpfs = true;
}
