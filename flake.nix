{
  description = "All About Olaf's development shell for NixOS";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      # Linux only: on a Mac, mise's own downloads run as they are.
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forEachSystem = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      devShells = forEachSystem (pkgs: {
        default = import ./nix/shell.nix { inherit pkgs; };
      });

      packages = nixpkgs.lib.genAttrs systems (system: {
        # Nix counts Xcode as unfree; this allows it and nothing else.
        xcode-xip =
          (import nixpkgs {
            inherit system;
            config.allowUnfreePredicate = package: nixpkgs.lib.hasPrefix "Xcode_" (package.name or "");
          }).callPackage
            ./nix/xcode.nix
            { };
      });
    };
}
