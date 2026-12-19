# 7400dell. Only what is specific to this hardware goes here, everything else is in ../common.
# Machine specific fixes (webcam, sleep, ...) get added below as you run into them.
{ ... }:

{
  imports = [
    ../common/config.nix
    ./hardware.nix
  ];

  drivers.intel.enable = true;

  # The release this machine was first installed with. Don't bump on an existing install.
  system.stateVersion = "26.11";
}
