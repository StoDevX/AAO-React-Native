# Compiles one of Expo's modules. Its podspec gives the files; its version
# comes from pnpm-lock.yaml.
{
  lib,
  jq,
  npm-package,
  podspec,
  swift-module,
}:
{
  name,
  npm,
  # Where its podspec is
  folder ? "/ios",
  # Whether it holds some C or Objective-C, which its Swift uses
  mixed ? true,
  # What a podspec copies in beside it as it loads
  source ? null,
  # What else swift-module.nix takes
  options ? { },
}:
let
  spec = podspec {
    inherit name npm;
    podspec = "${lib.removePrefix "/" "${folder}/${name}.podspec"}";
  };
in
swift-module (
  {
    inherit name;
    src = if source == null then "${npm-package npm}${folder}" else source (npm-package npm);
    sources = "${lib.getExe jq} -r '[.parts[].sources[] | select(endswith(\".swift\"))] | unique[]' ${spec}";
    installed = "$(realpath -e node_modules/${npm} || realpath -e node_modules/.pnpm/node_modules/${npm})${folder}";
    ios = "16.4";
    implicitImports = [ "UIKit" ];
    spec = if mixed then spec else null;
  }
  // options
)
