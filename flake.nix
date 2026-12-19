{
  description = "ZaneyOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    # Pinned to a fixed commit on purpose: darktable with AI (withAi) is not in
    # the binary cache and takes ~1h to compile, so it must not move on every
    # `fu`. Bump the commit by hand when you want a newer darktable.
    nixpkgs-darktable.url = "github:nixos/nixpkgs/31ecbaca1bdefa45dffc409f0250bd8039ea0010";
    # neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";

    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    # nixpkgs-camera-working.url = "github:nixos/nixpkgs?rev=5633bcff0c6162b9e4b5f1264264611e950c8ec7";

    agenix.url = "github:ryantm/agenix";

    stylix.url = "github:danth/stylix/release-26.11";
    fine-cmdline = {
      url = "github:VonHeikemen/fine-cmdline.nvim";
      flake = false;
    };
  };

  outputs =
    {
      nixpkgs,
      agenix,
      home-manager,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      username = "lbesnard";

      # One entry per machine. Each name needs a matching folder in ./hosts.
      hosts = [
        "loz_dell_nixos"
        "7400dell"
      ];

      mkHost =
        host:
        nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit system;
            inherit inputs;
            inherit username;
            inherit host;
            pkgs-unstable = import inputs.nixpkgs-unstable { inherit system; config.allowUnfree = true; };
            pkgs-darktable = import inputs.nixpkgs-darktable { inherit system; config.allowUnfree = true; };
          };
          modules = [
            agenix.nixosModules.default
            {
              age.secrets.tailscale_token = {
                file = secrets/tailscale_token.age;
              };
            }
            ./hosts/${host}
            agenix.nixosModules.default
            {
              environment.systemPackages = [ agenix.packages.${system}.default ];
            }
            inputs.stylix.nixosModules.stylix
            home-manager.nixosModules.home-manager
            {
              home-manager.extraSpecialArgs = {
                inherit username;
                inherit inputs;
                inherit host;
              };
              home-manager.useGlobalPkgs = false;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.users.${username} = import ./hosts/${host}/home.nix;
              environment.systemPackages = [ agenix.packages.${system}.default ];
            }
          ];
        };
    in
    {
      nixosConfigurations = nixpkgs.lib.genAttrs hosts mkHost;
    };
}
