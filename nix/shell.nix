{ pkgs }:
let
  inherit (pkgs) lib;
  mise = lib.importTOML ../mise.toml;

  npmTools = pkgs.callPackage ./npm-tools.nix { };

  # oxlint's type-aware half is a prebuilt Linux program, which NixOS will not
  # start directly. This hands the copy in node_modules to Nix's loader, so its
  # version stays the one package.json asks for.
  tsgolint = pkgs.writeShellScript "tsgolint" ''
    package="$(${pkgs.coreutils}/bin/realpath node_modules/oxlint-tsgolint)"
    exec ${pkgs.stdenv.cc.bintools.dynamicLinker} \
      "$package/../@oxlint-tsgolint/linux-${pkgs.stdenv.hostPlatform.node.arch}/tsgolint" "$@"
  '';
in
pkgs.mkShell {
  # nixpkgs' builds of what mise.toml installs. Their versions follow
  # flake.lock, so they can differ a little from the ones mise pins.
  packages = [
    pkgs.nodejs_24
    pkgs.pnpm_12
    pkgs.hk
    pkgs.shellcheck
    pkgs.zizmor
    pkgs.htmlq
    pkgs.ruby_3_4
    npmTools.changeset
    npmTools.source-map-explorer
    npmTools.flakiness

    pkgs.mise
    pkgs.jq
    # For the gems with C extensions
    pkgs.pkg-config
    pkgs.libyaml
    pkgs.libffi
  ];

  env = lib.filterAttrs (_: lib.isString) mise.env // {
    # mise runs the project's tasks here, and this shell brings their tools.
    MISE_DISABLE_TOOLS = lib.concatStringsSep "," (lib.attrNames mise.tools);
    # package.json names an exact pnpm, which pnpm would download and switch to.
    pnpm_config_manage_package_manager_versions = "false";
    OXLINT_TSGOLINT_PATH = "${tsgolint}";
    # Native add-ons in node_modules link libstdc++, which NixOS has no global copy of.
    LD_LIBRARY_PATH = lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ];
  };

  shellHook = ''
    # The Nix store is read-only, so gems go to the cache.
    export GEM_HOME="''${XDG_CACHE_HOME:-$HOME/.cache}/aao-gems"
    export PATH="$PWD/node_modules/.bin:$GEM_HOME/bin:$PATH"
  '';
}
