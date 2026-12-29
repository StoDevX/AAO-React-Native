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
  # What the app itself asks for, which comes before its modules
  app = lib.head (
    lib.splitString "\n\n  modules/" (lib.head (lib.splitString "\npackages:\n" lock))
  );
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
  # Where the lockfile holds more than one version, the one the app asks for
  entries = lib.splitString "\n      ${if lib.hasPrefix "@" name then "'${name}'" else name}:\n" app;
  asked =
    if lib.length entries < 2 then
      null
    else
      lib.head (
        builtins.match "        version: ([^(]+).*" (
          lib.elemAt (lib.splitString "\n" (lib.elemAt entries 1)) 1
        )
      );
  chosen =
    if lib.length found == 1 then
      lib.head found
    else
      lib.findSingle (entry: lib.head entry == asked) null null found;
  version = lib.elemAt chosen 0;
  patch = "${lib.replaceStrings [ "/" ] [ "__" ] name}@${version}.patch";
in
assert lib.assertMsg (chosen != null)
  "pnpm-lock.yaml should hold one version of ${name}, or say which the app uses";
stdenvNoCC.mkDerivation {
  pname = lib.replaceStrings [ "@" "/" ] [ "" "-" ] name;
  inherit version;
  src = fetchurl {
    url = "https://registry.npmjs.org/${name}/-/${baseNameOf name}-${version}.tgz";
    hash = lib.elemAt chosen 1;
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
