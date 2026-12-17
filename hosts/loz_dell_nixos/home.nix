{ ... }:

{
  imports = [ ../common/home.nix ];

  # The release this machine was first installed with. Don't bump on an existing install.
  home.stateVersion = "25.05";
}
