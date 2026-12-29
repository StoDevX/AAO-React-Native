# The whole toolchain as one folder, laid out as the home folder x86sim's
# installer would fill. Apple's license covers the SDK in it as it does the
# download: it must never be pushed to a public binary cache.
{
  lib,
  stdenvNoCC,
  fetchurl,
  actool,
  cocoapods,
  iphone-python,
  ipsw,
  macros,
  rcodesign,
  swift,
  swift-frontend,
  sweetpad,
  x86sim,
  x86sim-env,
  xcode-version,
  xcode-xip,
  xtool,
}:
stdenvNoCC.mkDerivation {
  pname = "ios-toolchain";
  version = xcode-version;
  dontUnpack = true;
  nativeBuildInputs = [ x86sim-env ];

  env = {
    inherit
      actool
      cocoapods
      ipsw
      macros
      rcodesign
      swift
      sweetpad
      x86sim
      xtool
      ;
    iphonePython = iphone-python;
    swiftFrontend = swift-frontend;
    xcode = xcode-xip;

    x86simVersion = "0.21.0";
    swiftVersion = swift.version;
    swiftFrontendHash = swift-frontend.src.outputHash;
    sweetpadVersion = sweetpad.version;
    xtoolRev = xtool.src.rev;
    # What x86sim 0.21.0 writes beside its own builds of these. A new x86sim
    # may change them; `x86sim dev status` says so when they are out of date.
    actoolStamp = "c148f4ea50e11bc8e3f590d0e06d5b5c1db9f8eea9dbf5d46640b8242d420029";
    cocoapodsStamp = "ruby 3.4.6, 4e912e2d12c76e5b";

    # The two downloads xtool would make, at the versions built into it.
    XTL_TOOLSET_TARBALL = fetchurl {
      url = "https://github.com/x86sim/darwin-tools-linux-llvm/releases/download/v1.2.0-x86sim.1/toolset-x86_64.tar.gz";
      hash = "sha256-AG9RMo+1nALp8KLCPYeEGI/cMCcz9DL/1mpLXKefyyg=";
    };
    XTL_OAM_TARBALL = fetchurl {
      url = "https://github.com/xtool-org/OpenAppleMacros/releases/download/v1.4.1/OpenAppleMacrosServer-x86_64.tar.gz";
      hash = "sha256-LYDJItCHPdiwqF4Z0QvX9Coa6j2zqF97bt9W/ptoeiE=";
    };
    LANG = "C.UTF-8";
  };

  buildPhase = ''
    mkdir $out
    HOME=$out x86sim-env bash ${./assemble.sh}
  '';
  dontInstall = true;
  disallowedReferences = [ xcode-xip ];
  # Mach-O files and scripts for Apple's layout; nothing here is Nix's to fix.
  dontFixup = true;
}
