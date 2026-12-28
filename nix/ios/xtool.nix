# x86sim's xtool, which turns Apple's Xcode download into an SDK for Linux.
{ fetchgit, swiftPackage, swift }:
let
  rev = "7a243e2f7efceaa059b40f4e5eb4860e22d9215e";
in
swiftPackage {
  pname = "xtool";
  version = "0-unstable-2026-12-12";
  src = fetchgit {
    url = "https://github.com/x86sim/xtool";
    inherit rev;
    hash = "sha256-jSEE0g0R21mjpwrJxbw1ZPCXeic5J3zV7oeGcQY8cf8=";
  };
  lock = ./locks/xtool.json;
  product = "xtool";
  # What it would otherwise read from git.
  env.XTOOL_VERSION = "commit ${rev}";
  # Its Swift libraries sit beside it, where its run path looks for them.
  installPhase = ''
    mkdir -p $out/lib/xtool $out/bin
    cp .build/release/xtool $out/lib/xtool/
    cp ${swift}/usr/lib/swift/linux/*.so $out/lib/xtool/
    ln -s ../lib/xtool/xtool $out/bin/xtool
  '';
}
