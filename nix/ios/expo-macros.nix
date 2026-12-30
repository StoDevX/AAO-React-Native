# Expo's Swift macros, which its npm package ships built for a Mac only
{
  npm-package,
  patchelf,
  removeReferencesTo,
  runCommand,
  swift,
  swift-compiler,
  swiftPackage,
}:
let
  package = npm-package "expo-modules-macros";

  built = swiftPackage {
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
  };
in
# The compiler that loads it brings the libraries it runs on. It holds the
# paths of what it was compiled from too, and reads none of those.
runCommand built.name
  {
    nativeBuildInputs = [
      patchelf
      removeReferencesTo
    ];
    disallowedReferences = [ swift ];
  }
  ''
    install -D -m755 ${built}/bin/ExpoModulesMacros $out/bin/ExpoModulesMacros
    patchelf --set-rpath ${swift-compiler}/usr/lib/swift/linux $out/bin/ExpoModulesMacros
    remove-references-to -t ${swift} $out/bin/ExpoModulesMacros
  ''
