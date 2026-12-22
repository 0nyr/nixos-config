# flake.nix for /etc/nixos/
{
  description = "Multi-system custom 0nyr's NixOS configuration";

  inputs = {
    # Official NixOS package source
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-26.05"; # Stable channel for rock-solid packages

    # Upgrade the public server independently of desktop packages.
    nixpkgs-zynzen.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Declarative disk partitioning for the zynzen server (used by nixos-anywhere)
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-zynzen";
    };

    # Secrets management (sops-nix) for the zynzen server
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs-zynzen";
    };
    nixos-secrets = {
      url = "git+ssh://git@github.com/0nyr/nixos-secrets.git?ref=main";
      flake = false;
    };

    # Home manager
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Minecraft grub2 theme
    #minegrub-theme.url = "github:Lxtharia/minegrub-theme"; # official repo
    #minegrub-theme.url = "github:ocfox/minegrub-theme"; # alternative older fork
    minegrub-theme.url = "github:0nyr/minegrub-theme"; # my fork with some fixes
  };

  outputs = {nixpkgs, nixpkgs-stable, ...} @ inputs:
  let
    system = "x86_64-linux";
    #       ↑ Swap it for your system if needed
    #       "aarch64-linux" / "x86_64-darwin" / "aarch64-darwin"
    pkgs = nixpkgs.legacyPackages.${system};
    pkgs-stable = import nixpkgs-stable {
      inherit system;
      config.allowUnfree = true;
    };
  in {
    # Machine-based system configurations
    nixosConfigurations = {
      "Aezyr-Workstation" = nixpkgs.lib.nixosSystem {
        system = system;
        specialArgs = { inherit inputs pkgs-stable; };
        modules = [ ./hosts/aezyr/configuration.nix ];
      };
      "Kenzae-Laptop" = nixpkgs.lib.nixosSystem {
        system = system;
        specialArgs = { inherit inputs pkgs-stable; };
        modules = [ ./hosts/kenzae/configuration.nix ];
      };

      # Headless OVH VPS: public web infrastructure (Caddy + static sites + analytics).
      "zynzen" = inputs.nixpkgs-zynzen.lib.nixosSystem {
        system = system;
        specialArgs = { inherit inputs; };
        modules = [
          inputs.disko.nixosModules.disko
          inputs.sops-nix.nixosModules.sops
          ./hosts/zynzen/configuration.nix
        ];
      };
    };

    # development shell
    devShells.${system}.default = pkgs.mkShell {
      TEST_ENV_VAR = "Hello, world!";
    };
  };
}
