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
  sourceRoot = package.name;
  lock = ./locks/expo-macros.json;
  product = "ExpoModulesMacrosTool";
  installPhase = ''
    install -D -m755 .build/release/ExpoModulesMacrosTool $out/bin/ExpoModulesMacros
    ${patchelf}/bin/patchelf --set-rpath ${swift}/usr/lib/swift/linux $out/bin/ExpoModulesMacros
  '';
}
