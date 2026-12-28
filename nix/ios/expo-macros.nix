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
  version = "0.20.0";
  src = fetchurl {
    url = "https://registry.npmjs.org/expo-modules-macros/-/expo-modules-macros-${version}.tgz";
    hash = "sha512-Ekgb5c9LQPM9CPnmDZdeWcOa1eBbCDUGrgdN5lIFNH2GWDUf9doeAOK7IqQOOVviamy37eIp5FW+N1zyrIwzoA==";
  };
  sourceRoot = "package/apple";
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
