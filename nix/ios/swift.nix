# swift.org's Swift for Ubuntu, at the version x86sim pins. Its programs run
# only inside the environment in swift-env.nix.
{ stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation rec {
  pname = "swift-ubuntu";
  version = "6.4.4";
  src = fetchurl {
    url = "https://download.swift.org/swift-${version}-release/ubuntu2604/swift-${version}-RELEASE/swift-${version}-RELEASE-ubuntu26.04.tar.gz";
    hash = "sha256-TVhf8JZKiPlun85L2pp0m1JWUz0zU1EPYkZwcJnS21c=";
  };
  # x86sim's setup makes these edits to how .strings files are encoded, and
  # could not once Swift is in the read-only store.
  installPhase = ''
    substituteInPlace usr/share/pm/SwiftBuild_SWBCore.bundle/{Core,Native}BuildSystem.xcspec \
      --replace-fail 'DefaultValue = "UTF-16";' 'DefaultValue = "binary";'
    substituteInPlace usr/share/pm/SwiftBuild_SWBUniversalPlatform.bundle/CopyStringsFile.xcspec \
      --replace-fail '"$(InputFileTextEncoding)"' '"$(InputFileTextEncoding:default=utf-8)"'
    mkdir $out
    cp -a usr $out/
  '';
  dontFixup = true;
}
