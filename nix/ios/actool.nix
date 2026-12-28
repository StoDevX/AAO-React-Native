# x86sim's actool, which compiles asset catalogs and app icons.
{ swiftPackage, x86sim }:
swiftPackage {
  pname = "actool";
  version = "0.21.0";
  src = "${x86sim}/usr/share/x86sim/payload/tools/dev/actool";
  lock = ./locks/actool.json;
  product = "actool";
  buildFlags = [ "--static-swift-stdlib" ];
  installPhase = ''
    install -D .build/release/actool $out/bin/actool
  '';
}
