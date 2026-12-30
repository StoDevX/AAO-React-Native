{
  description = "All About Olaf's development shell for NixOS, and its iOS toolchain for Linux";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  inputs.nix2container = {
    url = "github:nlewo/nix2container";
    inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    { nixpkgs, nix2container, ... }:
    let
      # Linux only: on a Mac, mise's own downloads run as they are.
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      # Nix counts Xcode as unfree; this allows it and nothing else.
      xcodeFor =
        system:
        (import nixpkgs {
          inherit system;
          config.allowUnfreePredicate = package: nixpkgs.lib.hasPrefix "Xcode_" (package.name or "");
        }).callPackage
          ./nix/xcode.nix
          { };
    in
    {
      devShells = forEachSystem (pkgs: {
        default = import ./nix/shell.nix { inherit pkgs; };
      });

      packages = nixpkgs.lib.genAttrs systems (system: {
        xcode-xip = xcodeFor system;
      });

      legacyPackages = forEachSystem (
        pkgs:
        {
          npm-tools = pkgs.callPackage ./nix/npm-tools.nix { };
        }
        # Intel only: x86sim's release is.
        // nixpkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          ios = import ./nix/ios {
            inherit pkgs;
            xcode-xip = xcodeFor pkgs.stdenv.hostPlatform.system;
            inherit (nix2container.packages.${pkgs.stdenv.hostPlatform.system}) nix2container;
          };
        }
      );
    };
}
