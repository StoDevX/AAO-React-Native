# What pnpm needs to install the app's npm packages: package.json and the
# lockfile without the tools that only its developers use, and the patches.
#
# Nix makes this while it works out what to build, then names it for its
# contents. So a new version of the linter leaves it, and every build that reads
# it, as they were.
{
  lib,
  runCommand,
  nodejs_24,
  yj,
}:
let
  # The developer packages that a build does use. One that is missing stops the
  # build that needs it.
  tools = [
    "@babel/core"
    "@babel/preset-typescript"
    "@expo/config-plugins"
    "@expo/metro-config"
    "babel-plugin-transform-remove-console"
    "babel-preset-expo"
    "js-yaml"
    "xcode"
  ];
  rest = lib.fileset.toSource {
    root = ../..;
    fileset = lib.fileset.unions [
      ../../patches
      ../../pnpm-workspace.yaml
      (lib.fileset.fileFilter (file: file.name == "package.json") ../../modules)
    ];
  };
in
builtins.path {
  name = "app-packages";
  path =
    runCommand "app-packages"
      {
        nativeBuildInputs = [
          nodejs_24
          yj
        ];
      }
      ''
        cp -r ${rest} $out
        chmod -R u+w $out
        yj <${../../pnpm-lock.yaml} >lock.json
        node ${../../scripts/app-packages.mjs} ${../../package.json} lock.json $out \
          ${lib.escapeShellArgs tools}
      '';
}
