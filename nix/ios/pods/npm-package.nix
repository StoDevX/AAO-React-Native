# One npm package at the version and hash in pnpm-lock.yaml, with this repo's
# patch for it. Only those reach the derivation, so the rest of the lockfile
# can change without rebuilding it.
{
  lib,
  fetchurl,
  stdenvNoCC,
}:
let
  root = ../../..;
  lock = builtins.readFile (root + "/pnpm-lock.yaml");
  packages = lib.head (lib.splitString "\nsnapshots:\n" (lib.last (lib.splitString "\npackages:\n" lock)));
in
name:
let
  key = if lib.hasPrefix "@" name then "'${name}@" else "${name}@";
  read =
    entry:
    builtins.match "([^:']+)'?:\n    resolution: [{]integrity: ([^}]+)[}]" (
      lib.concatStringsSep "\n" (lib.take 2 (lib.splitString "\n" entry))
    );
  found = map read (lib.tail (lib.splitString "\n  ${key}" packages));
  version = lib.elemAt (lib.head found) 0;
  patch = "${lib.replaceStrings [ "/" ] [ "__" ] name}@${version}.patch";
in
assert lib.assertMsg (lib.length found == 1 && lib.head found != null)
  "pnpm-lock.yaml should hold exactly one version of ${name}";
stdenvNoCC.mkDerivation {
  pname = lib.replaceStrings [ "@" "/" ] [ "" "-" ] name;
  inherit version;
  src = fetchurl {
    url = "https://registry.npmjs.org/${name}/-/${baseNameOf name}-${version}.tgz";
    hash = lib.elemAt (lib.head found) 1;
  };
  patches = lib.optional (builtins.pathExists (root + "/patches/${patch}")) (
    builtins.path {
      name = lib.replaceStrings [ "@" ] [ "-" ] patch;
      path = root + "/patches/${patch}";
    }
  );
  installPhase = "cp -r . $out";
  dontFixup = true;
}
