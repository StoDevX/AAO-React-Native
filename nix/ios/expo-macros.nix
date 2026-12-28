# Expo's Swift macros, which its npm package ships built for a Mac only. The
# version has to be the one in pnpm-lock.yaml.
{
  fetchurl,
  patchelf,
  swift,
  swiftPackage,
}:
swiftPackage rec {
  pname = "ExpoModulesMacros";
  version = "0.33.0";
  src = fetchurl {
    url = "https://registry.npmjs.org/expo-modules-macros/-/expo-modules-macros-${version}.tgz";
    hash = "sha512-ddrT2jbYPYmiHmzcYOixRemFUUK9qQEb5pOBWgoFoW0gj3sGld1CZX0GwblUXeZMyEX65S9vc1bEhIAGVDRA9w==";
  };
  sourceRoot = "package";
  lock = ./locks/expo-macros.json;
  product = "ExpoModulesMacrosTool";
  installPhase = ''
    install -D -m755 .build/release/ExpoModulesMacrosTool $out/bin/ExpoModulesMacros
    ${patchelf}/bin/patchelf --set-rpath ${swift}/usr/lib/swift/linux $out/bin/ExpoModulesMacros
  '';
}
