# The toolchain that builds the iOS app on Linux, from x86sim's release and the
# sources it pins (tools/dev/pins.toml inside it).
{
  pkgs,
  nix2container,
  xcode-xip,
}:
pkgs.lib.makeScope pkgs.newScope (self: {
  inherit nix2container xcode-xip;

  x86sim = pkgs.appimageTools.extract {
    pname = "x86sim";
    version = "0.21.0";
    src = pkgs.fetchurl {
      url = "https://github.com/x86sim/x86sim/releases/download/v0.21.0/x86sim-0.21.0-x86_64.AppImage";
      hash = "sha256-dXuU2r43XhiuhJBKatV9gjswH6bvRotYiehy5BDTqL4=";
    };
  };

  swift = self.callPackage ./swift.nix { };
  swift-env = self.callPackage ./swift-env.nix { };
  # What x86sim itself runs in: the same, with the tools its commands call.
  x86sim-env = self.callPackage ./swift-env.nix {
    name = "x86sim-env";
    extraPackages = pkgs: [
      pkgs.python3
      pkgs.rsync
      pkgs.file
      pkgs.jq
      pkgs.unzip
      pkgs.zip
      pkgs.which
      pkgs.procps
      pkgs.iproute2
      pkgs.util-linux
      pkgs.libx11
      pkgs.libxrandr
      pkgs.libxext
      # For asset catalogs holding SVG, PDF and HEIC images
      pkgs.librsvg
      pkgs.poppler-utils
      pkgs.libheif
    ];
  };
  swift-dependencies = self.callPackage ./swift-dependencies.nix { };
  swiftPackage = self.callPackage ./swift-package.nix { };
  xtool = self.callPackage ./xtool.nix { };
  macros = self.callPackage ./macros.nix { };
  actool = self.callPackage ./actool.nix { };
  expo-macros = self.callPackage ./expo-macros.nix { };
  toolchain = self.callPackage ./toolchain.nix { };
  ios-env = self.callPackage ./ios-env.nix { };
  image = self.callPackage ./image.nix { };
  npm-packages = self.callPackage ./npm-packages.nix { };
  project = self.callPackage ./project.nix { };
  react-native-prebuilt = self.callPackage ./pods/react-native-prebuilt.nix { };
  codegen = self.callPackage ./pods/codegen.nix { };
  pod-screens = self.callPackage ./pods/screens.nix { };
  app = self.callPackage ./app.nix { };
  javascript = self.callPackage ./javascript.nix { };
  simulator-app = self.callPackage ./simulator-app.nix { };
  pod-downloads = import ./pod-downloads.nix { inherit (pkgs) fetchurl runCommand unzip; };
  cocoapods = self.callPackage ./cocoapods.nix { };
  iphone-python = self.callPackage ./iphone-python.nix { };

  inherit (self.callPackage ./downloads.nix { })
    rcodesign
    ipsw
    sweetpad
    portable-ruby
    swift-frontend
    ;
})
