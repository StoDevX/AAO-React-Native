# The server that expands Apple's Swift macros (#Preview, @State and so on),
# with x86sim's patches.
{ fetchgit, swiftPackage, x86sim }:
swiftPackage {
  pname = "open-apple-macros";
  version = "1.4.1";
  src = fetchgit {
    url = "https://github.com/joshuaswarren/OpenAppleMacros";
    rev = "cb003a1763b08947dd37376ed8240cbfb4745c32";
    hash = "sha256-2a3jhdvpHNKtzIC5mTjD5pRxV1r9wA/7RD8GfnDLEZE=";
  };
  patches = map (name: "${x86sim}/usr/share/x86sim/payload/tools/dev/patches/OpenAppleMacros-${name}.patch") [
    "backticked-state"
    "entry-optional-default"
    "static-state"
  ];
  lock = ./locks/oam.json;
  product = "OpenAppleMacrosServer";
  buildFlags = [ "--static-swift-stdlib" ];
  installPhase = ''
    install -D .build/release/OpenAppleMacrosServer $out/bin/OpenAppleMacrosServer
  '';
}
