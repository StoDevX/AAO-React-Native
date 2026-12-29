# Expo's Swift macros, which its npm package ships built for a Mac only
{
  npm-package,
  patchelf,
  swift,
  swiftPackage,
}:
let
  package = npm-package "expo-modules-macros";
in
swiftPackage {
  pname = "ExpoModulesMacros";
  inherit (package) version;
  src = package;
  sourceRoot = "${package.name}/apple";
  lock = ./locks/expo-macros.json;
  installPhase = ''
    mkdir -p $out/bin
    for name in ExpoModulesMacros-tool ExpoModulesMacros; do
      if test -f .build/release/$name; then
        install -m755 .build/release/$name $out/bin/ExpoModulesMacros
        break
      fi
    done
    ${patchelf}/bin/patchelf --set-rpath ${swift}/usr/lib/swift/linux $out/bin/ExpoModulesMacros
  '';
}
