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
      xcodes = nixpkgs.lib.importJSON ./nix/xcode.json;

      iosFor =
        pkgs: xcode-version:
        import ./nix/ios {
          inherit pkgs xcode-version;
          xcode-xip = xcodeFor pkgs.stdenv.hostPlatform.system xcode-version;
          inherit (nix2container.packages.${pkgs.stdenv.hostPlatform.system}) nix2container;
        };
    in
    {
      devShells = forEachSystem (pkgs: {
        default = import ./nix/shell.nix { inherit pkgs; };
      });

      packages = nixpkgs.lib.genAttrs systems (system: {
        xcode-xip = xcodeFor system xcodes.default;
      });

      legacyPackages = forEachSystem (
        pkgs:
        {
          npm-tools = pkgs.callPackage ./nix/npm-tools.nix { };
        }
        # Intel only: x86sim's release is.
        // nixpkgs.lib.optionalAttrs (pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
          ios = iosFor pkgs xcodes.default;
          # The same with each Xcode in nix/xcode.json, to try one before it is
          # the default: .#ios-with-xcode."27.2".simulator-app
          ios-with-xcode = nixpkgs.lib.mapAttrs (version: _: iosFor pkgs version) xcodes.versions;
        }
      );
    };
}
