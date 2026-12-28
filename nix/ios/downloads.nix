# Programs x86sim downloads ready-made, at the versions and hashes in its
# tools/dev/pins.toml. Each is unpacked and otherwise left alone.
{ stdenvNoCC, fetchurl }:
let
  unpacked =
    {
      pname,
      version,
      url,
      sha256,
    }:
    stdenvNoCC.mkDerivation {
      inherit pname version;
      src = fetchurl { inherit url sha256; };
      sourceRoot = ".";
      installPhase = ''
        mkdir $out
        cp -a . $out/
        rm -f $out/env-vars
      '';
      dontFixup = true;
    };
in
{
  rcodesign = unpacked rec {
    pname = "rcodesign";
    version = "0.29.0";
    url = "https://github.com/indygreg/apple-platform-rs/releases/download/apple-codesign%2F${version}/apple-codesign-${version}-x86_64-unknown-linux-musl.tar.gz";
    sha256 = "dbe85cedd8ee4217b64e9a0e4c2aef92ab8bcaaa41f20bde99781ff02e600002";
  };
  ipsw = unpacked rec {
    pname = "ipsw";
    version = "3.1.743";
    url = "https://github.com/blacktop/ipsw/releases/download/v${version}/ipsw_${version}_linux_x86_64.tar.gz";
    sha256 = "56e9ba754781dfeaa3b84f733ad25e63ef8e2683214a321e06b31a0d85f95e4c";
  };
  # Swift Build, and the xcodebuild front end over it
  sweetpad = unpacked rec {
    pname = "sweetpad";
    version = "0.1.29";
    url = "https://github.com/sweetpad-dev/sweetpad/releases/download/cli-v${version}/sweetpad-cli-${version}-linux-x64.tar.gz";
    sha256 = "98a79be69c11670fc5ed053e5f6ea8cfbd52d0a0e44666309b9661bfdc3b2b96";
  };
  portable-ruby = unpacked rec {
    pname = "portable-ruby";
    version = "3.4.6";
    url = "https://github.com/Homebrew/homebrew-portable-ruby/releases/download/${version}/portable-ruby-${version}.x86_64_linux.bottle.tar.gz";
    sha256 = "40932a3950ccc8bf9d13d98e692e5518427cc66b4f9520956cec349629d25259";
  };
  # The compiler proper, with x86sim's changes
  swift-frontend = unpacked rec {
    pname = "swift-frontend";
    version = "6.4.4";
    url = "https://github.com/x86sim/swift/releases/download/swift-${version}-x86sim1/swift-frontend-${version}-x86_64-linux.tar.xz";
    sha256 = "419ee7d96a2739c9e59206125c3b29e1679e2d72d49c7582eae9edba27984308";
  };
}
