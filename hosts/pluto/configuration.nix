{ config, flake, machine-name, pkgs, ... }:
let
  common = import ../common.nix { inherit config flake machine-name pkgs; };
in
{
  imports = [
    "${common.nix-darwin}/modules/security/pam.nix"
  ];

  security.pam.services.sudo_local.touchIdAuth = true;

  conf.jix = {
    enable = true;
    enableDirenv = true;
    overrideDirenv = true;
    comma = true;
  };

  users.users.jacobi.openssh.authorizedKeys.keys = with common.pubkeys; [
    galaxyboss
    milkyway
    voyager
  ];

  system.stateVersion = 5;
  inherit (common) nix;

  # services.llama-server.servers.llama3 = {
  #   enable = false;
  #   port = 8012;
  #   model = "/opt/box/models/Llama-3.2-3B-Instruct-Q8_0.gguf";
  #   ngl = 41;
  # };
  services =
    {
      koboldcpp.servers = {
        # minicpm = {
        #   enable = true;
        #   port = 5001;
        #   model = modelPath "MiniCPM-V-2_6-Q8_0.gguf";
        #   mmproj = modelPath "mmproj-MiniCPM-V-2_6-f16.gguf";
        #   gpulayers = -1;
        # };
      };
      llama-server.servers = {
        # gemma3 = {
        #   enable = true;
        #   package = pkgs.llama-cpp-latest;
        #   port = 8012;
        #   model = modelPath "gemma-3-27b-it-Q5_K_M.gguf";
        #   extraFlags = ''--ctx-size 16384 --seed 3407 --prio 2 --temp 1.0 --repeat-penalty 1.0 --min-p 0.01 --top-k 64 --top-p 0.95'';
        #   ngl = 99;
        # };
        # qwen-25-coder-7b = {
        #   enable = true;
        #   package = pkgs.llama-cpp-latest;
        #   port = 8014;
        #   model = modelPath "Qwen2.5.1-Coder-7B-Instruct-Q6_K_L.gguf";
        #   ngl = 81;
        # };
      };
    };
}
