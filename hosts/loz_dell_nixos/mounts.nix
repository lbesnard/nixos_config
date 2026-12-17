# NFS pictures shares, mounted on demand: opening the directory (or running the
# matching mount_*_pics command) mounts it, and 10 minutes idle unmounts it.
# Kept out of hardware.nix, which is replaced by the output of
# `nixos-generate-config` on a fresh install.
{ lib, pkgs, ... }:

let
  shares = {
    beefunk = "beefunk.lan:/media/lbesnard/beefunk_12tb_c/pictures";
    efunknuc = "evrynucfunk.lan:/media/beefunk_12tb_1/pictures";
  };
in
{
  boot.supportedFilesystems.nfs = true;

  fileSystems = lib.mapAttrs' (
    name: device:
    lib.nameValuePair "/mnt/${name}_pics" {
      inherit device;
      fsType = "nfs";
      options = [
        "nfsvers=3"
        "proto=tcp"
        "nolock"
        "soft"
        "timeo=30" # tenths of a second, per request
        "retrans=2"
        "retry=0"
        "noauto"
        "nofail"
        "_netdev"
        "x-systemd.automount"
        "x-systemd.mount-timeout=10s" # give up if the server is unreachable
        "x-systemd.idle-timeout=10min" # unmount when unused
      ];
    }
  ) shares;

  environment.systemPackages = lib.mapAttrsToList (
    name: _:
    pkgs.writeShellScriptBin "mount_${name}_pics" ''
      dir=/mnt/${name}_pics
      if timeout 15 ls "$dir/" >/dev/null; then
        echo "mounted: $dir"
      else
        echo "could not mount $dir (server unreachable?)" >&2
        exit 1
      fi
    ''
  ) shares;
}
