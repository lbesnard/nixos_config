{
  pkgs,
  username,
  ...
}:

let
  inherit (import ./variables.nix) gitUsername;
in
{

  users.users = {
    "${username}" = {
      homeMode = "755";
      isNormalUser = true;
      description = "${gitUsername}";
      extraGroups = [
        "networkmanager"
        "wheel"
        "libvirtd"
        "scanner"
        "lp"
        "docker"
        "ydotool"
        "video"
      ];
      shell = pkgs.zsh;
      # SSH is key-only (see services.openssh in config.nix). This is ~/.ssh/id_rsa.pub.
      openssh.authorizedKeys.keys = [
        "ssh-rsa AAAAB3NzaC1yc2EAAAABIwAAAQEA2lrjYana/MjsJoUQEehgsaPRH34Y105ixsVBxJMX6XXMm0O7jtH4/eUqsSTgqO3cpzIPCSd8qy4CJ9u7Hh372SB0WEiunBr0VLa3VjbyG4MfIHkERYOnMh5L7Xb5epHA2wZjvZ2belGTtemgSd4Rc6KIFmeiBMUMg43LOyaBbjysNdJNOJbCwDXor2xz2QjX3K0n91o/Hj377qXo2SgLQ5kInnptQ6O/4+nq22x3af+rEM0HamFHua2zlLBb3r3DVqCNFAUU6dxLQ7LJ9Jt/FVBWZ0rbURkTo2bAFOcmfmmj1dhmCnxP2xKtO69KiX77gcbyHd7W2vfuy0tWpIuU5Q=="
      ];

      ignoreShellProgramCheck = true;
    };
    # "newuser" = {
    #   homeMode = "755";
    #   isNormalUser = true;
    #   description = "New user account";
    #   extraGroups = [ "networkmanager" "wheel" "libvirtd" ];
    #   shell = pkgs.bash;
    #   ignoreShellProgramCheck = true;
    #   packages = with pkgs; [];
    # };
  };
}
