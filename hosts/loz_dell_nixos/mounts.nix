# Hand-written mounts. Kept out of hardware.nix, which is replaced by the output of
# `nixos-generate-config` on a fresh install.
{ ... }:

{
  fileSystems."/mnt/brownfunk_pictures" = {
    device = "lbesnard@brownfunk.lan:/media/lbesnard/bfunk_12tb_1/pictures";
    fsType = "fuse.sshfs";
    options = [
      "identityfile=/etc/ssh/ssh_host_ed25519_key"
      # "identityfile=/home/lbesnard/.ssh/id_rsa"
      "idmap=user"
      "debug" # access via journalctl -u $(systemd-escape -p /mnt/brownfunk_pictures/).mount
      "noauto" # to not block system boot
      "_netdev"
      "x-systemd.automount" # mount on demand
      "x-systemd.requires=network-online.target"
      "x-systemd.after=network-online.target"
      "default_permissions"
      # SSH options
      "reconnect" # handle connection drops
      "ServerAliveInterval=15" # keep connections alive
      "ConnectTimeout=5" # fail fast when away from the home network
      "x-systemd.mount-timeout=10s" # don't hang activation for a minute
      "allow_other" # < don't restrict access to only the user which `mount`s it (because that's probably systemd who mounts it, not you)
      "user" # < allow manual `mount`ing, as ordinary user.
      "_netdev"
    ];
  };
  boot.supportedFilesystems."fuse.sshfs" = true;
  boot.supportedFilesystems.nfs = true;
}
