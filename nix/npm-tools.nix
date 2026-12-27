# The npm programs mise.toml asks for that nixpkgs lacks, each installed from
# the lockfile mise keeps for it, so its dependencies are pinned too.
#
# After changing one's version in mise.toml and running `mise lock`, set its
# hash to lib.fakeHash and build it: Nix prints the new one.
{
  lib,
  stdenvNoCC,
  fetchPnpmDeps,
  pnpmConfigHook,
  makeWrapper,
  nodejs_24,
  pnpm_12,
}:
let
  lock = lib.importTOML ../mise.lock;

  npmTool =
    package:
    { command, hash }:
    let
      locked = lib.head lock.tools."npm:${package}";
    in
    stdenvNoCC.mkDerivation (final: {
      pname = command;
      inherit (locked) version;

      # Named, since a lockfile folder can hold a "~", which a store path cannot.
      src = builtins.path {
        name = "${command}-lock";
        path = ../. + "/${locked.aube.path}";
      };
      # mise names its lockfile for its own installer; the format is pnpm's.
      postPatch = ''
        test -f pnpm-lock.yaml || cp *-lock.yaml pnpm-lock.yaml
      '';

      pnpmDeps = fetchPnpmDeps {
        inherit (final) pname version src postPatch;
        inherit hash;
        pnpm = pnpm_12;
        fetcherVersion = 5;
      };

      nativeBuildInputs = [
        makeWrapper
        nodejs_24
        pnpm_12
        pnpmConfigHook
      ];

      dontBuild = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/lib" "$out/bin"
        cp -a package.json node_modules "$out/lib/"
        makeWrapper "$out/lib/node_modules/.bin/${command}" "$out/bin/${command}" \
          --prefix PATH : ${lib.makeBinPath [ nodejs_24 ]}
        runHook postInstall
      '';

      meta.mainProgram = command;
    });
in
{
  changeset = npmTool "@changesets/cli" {
    command = "changeset";
    hash = "sha256-1rbV7OGzkZs1flyZOPJyU1qlhw/qZmNS5vf+i0ugvyQ=";
  };
  source-map-explorer = npmTool "source-map-explorer" {
    command = "source-map-explorer";
    hash = "sha256-kc173LizfuH00ruRN79Ywm7cTNHzpAsWqyxtuGC45gc=";
  };
  flakiness = npmTool "flakiness" {
    command = "flakiness";
    hash = "sha256-XiZZX423An86csPpWGx+bXr66n1aNeqNibsp93wq2eE=";
  };
}
