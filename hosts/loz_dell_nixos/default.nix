# Dell Latitude 7450 (Meteor Lake). Only what is specific to this hardware goes here,
# everything else is in ../common.
{ pkgs, lib, ... }:

{
  imports = [
    ../common/config.nix
    ./hardware.nix
  ];

  drivers.intel.enable = true;

  nixpkgs.overlays = [
    # Override ipu6-camera-hal to build with ipu6epmtl platform plugin.
    # Nixpkgs ships with -DIPU_VERSIONS=ipu6 (generic) but the Meteor Lake
    # camera HAL needs ipu6epmtl.so — which only exists when built with
    # -DIPU_VERSIONS=ipu6epmtl.
    (_final: prev: {
      ipu6-camera-hal = prev.ipu6-camera-hal.overrideAttrs (old: {
        cmakeFlags = builtins.map
          (f: if lib.strings.hasPrefix "-DIPU_VERSIONS=" f then "-DIPU_VERSIONS=ipu6epmtl" else f)
          old.cmakeFlags;
      });
    })
  ];

  boot = {
    # The out-of-tree ov02e10 from ipu6-drivers installs under updates/ and
    # shadows the in-tree driver. It fails to probe on this laptop
    # ("failed to find sensor: -121"); the in-tree one works, so drop it.
    kernelPackages = pkgs.linuxPackages_zen.extend (
      _self: super: {
        ipu6-drivers = super.ipu6-drivers.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            find $out -name 'ov02e10.ko*' -delete
          '';
        });
      }
    );
    # Meteor Lake i915 + s2idle has known resume glitches/freezes tied to
    # Panel Self Refresh; disabling PSR trades a bit of power for reliability.
    kernelParams = [ "i915.enable_psr=0" ];
  };

  # Intel IPU6 webcam. Enables ipu6epmtl camera HAL + libcamera bridge so apps
  # can use the built-in camera.
  hardware.ipu6 = {
    enable = true;
    platform = "ipu6epmtl";
  };

  # AR0234 sensor only supports 1280x960 and 1920x1200 (4:3).
  # - height=960 fixes the default 1280x720 the HAL rejects
  # - pipeline caps force icamerasrc to negotiate 1280x960 from the start,
  #   rather than defaulting to 1920x1080 NV12 which also gets rejected
  services.v4l2-relayd.instances.ipu6 = {
    input.pipeline = lib.mkForce "icamerasrc ! capsfilter caps=video/x-raw,format=NV12,width=1280,height=960,framerate=30/1";
    input.height = 960;
  };

  # The release this machine was first installed with. Don't bump on an existing install.
  system.stateVersion = "25.05";
}
